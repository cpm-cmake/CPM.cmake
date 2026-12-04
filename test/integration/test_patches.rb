require_relative './lib'

class Patches < IntegrationTest
  def setup
    @project = make_project
    @source = File.join(@project.src_dir, 'dependency with spaces')
    FileUtils.mkdir_p @source
    File.binwrite File.join(@source, 'input.txt'), "old\nmiddle\nlast\n"
    File.write File.join(@source, 'CMakeLists.txt'), <<~CMAKE
      file(STRINGS "${CMAKE_CURRENT_LIST_DIR}/input.txt" first LIMIT_COUNT 1)
      if(NOT first STREQUAL "patched")
        message(FATAL_ERROR "Dependency configured before patching")
      endif()
      file(WRITE "${CMAKE_BINARY_DIR}/dependency-configured" "")
    CMAKE
    write_patch 'first patch.diff', 'old', 'intermediate'
    write_patch 'second.diff', 'intermediate', 'patched'
  end

  # Git's update step can rerun on configure even when the checkout has not changed.
  def test_uncached_git_patches_in_order_and_does_not_repeat
    File.write File.join(@source, '.gitattributes'), "* -text\n"
    git 'init', '-q'
    git 'add', '.'
    git '-c', 'user.name=Test', '-c', 'user.email=test@example.com', 'commit', '-qm', 'initial'
    write_project %(GIT_REPOSITORY "#{@source}" GIT_TAG #{git('rev-parse', 'HEAD').strip})

    2.times { assert_success @project.configure }
    assert_equal "patched\nmiddle\nlast\n", contents
  end

  # For include(), the declaring file and the CMake source directory differ.
  def test_relative_patches_are_resolved_from_the_declaring_file
    FileUtils.mkdir_p File.join(@project.src_dir, 'packages')
    @project.create_file 'packages/dep.cmake', <<~CMAKE
      CPMAddPackage(NAME dep SOURCE_DIR "#{@source}" PATCHES "../first patch.diff" "../second.diff")
    CMAKE
    @project.create_file 'CMakeLists.txt', <<~CMAKE
      cmake_minimum_required(VERSION 3.14...3.31)
      project(Patches NONE)
      include("%{cpm_path}")
      include(packages/dep.cmake)
    CMAKE

    assert_success @project.configure
    assert_equal "patched\nmiddle\nlast\n", contents(@source)
  end

  # FetchContent can skip downloading and go straight to configuring an override.
  def test_fetchcontent_override_is_patched_before_configuration
    bracketed = File.join(@project.src_dir, 'dependency [override]')
    FileUtils.mv @source, bracketed
    @source = bracketed
    nested = File.join(@source, 'nested')
    FileUtils.mkdir_p nested
    lists = File.join(@source, 'CMakeLists.txt')
    File.write File.join(nested, 'CMakeLists.txt'), File.read(lists).sub('/input.txt', '/../input.txt')
    File.delete lists
    write_project 'GIT_REPOSITORY unused SOURCE_SUBDIR nested',
                  before: %(set(FETCHCONTENT_SOURCE_DIR_DEP "#{@source}"))

    assert_success @project.configure
    assert_equal "patched\nmiddle\nlast\n", contents(@source)
    assert File.file?(File.join(@project.bin_dir, 'dependency-configured'))
  end

  # Reset downloaded files cannot pass as patched, even in DOWNLOAD_ONLY mode.
  def test_custom_download_command_patches_without_configuring
    write_project "#{local_download_command} DOWNLOAD_ONLY YES"

    2.times { assert_success @project.configure }
    assert_equal "patched\nmiddle\nlast\n", contents
    assert_false File.exist?(File.join(@project.bin_dir, 'dependency-configured'))

    File.binwrite File.join(source_dir, 'input.txt'), "old\nmiddle\nlast\n"
    assert_patch_failure(/Patched file 'input.txt' has changed/)
  end

  # Building the consumer requires both the patched declaration and its implementation.
  def test_custom_download_command_builds_patched_dependency
    File.write File.join(@source, 'CMakeLists.txt'), <<~CMAKE
      add_library(patch_fixture STATIC library.cpp)
      add_library(PatchFixture::Library ALIAS patch_fixture)
      target_include_directories(patch_fixture PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
    CMAKE
    File.binwrite File.join(@source, 'library.hpp'), "int original();\n"
    File.binwrite File.join(@source, 'library.cpp'), "int original() { return 0; }\n"
    File.write File.join(@project.src_dir, 'main.cpp'), <<~CPP
      #include "library.hpp"
      int main() { return patched(); }
    CPP

    write_patch 'header.diff', 'int original();', 'int patched();', target: 'library.hpp'
    write_patch 'library.diff', 'int original() { return 0; }', 'int patched() { return 0; }',
                target: 'library.cpp'
    write_project local_download_command, patches: %w[header.diff library.diff], before: <<~CMAKE
      enable_language(CXX)
      add_executable(consumer main.cpp)
      target_link_libraries(consumer PRIVATE PatchFixture::Library)
    CMAKE

    assert_success @project.configure
    assert_success @project.build
  end

  # Two build directories can share identical patches without sharing their filenames.
  def test_shared_cache_uses_patch_content_instead_of_build_or_patch_paths
    archive = archive_source(@source, 'dependency.zip')
    ENV['CPM_SOURCE_CACHE'] = File.join(@project.src_dir, 'cache')
    args = %(URL "#{archive}")
    write_project args
    assert_success @project.configure
    original = source_dir

    FileUtils.cp File.join(@project.src_dir, 'second.diff'), File.join(@project.src_dir, 'copy.diff')
    write_project args, patches: ['first patch.diff', File.join(@project.src_dir, 'copy.diff')]
    use_another_build 'reuse'
    assert_success @project.configure
    assert_same_path original, source_dir

    write_patch 'copy.diff', 'intermediate', 'patched', "@@ -3 +3 @@\n-last\n+changed\n"
    use_another_build 'edited'
    assert_success @project.configure
    assert_not_equal original, source_dir
    assert_equal "patched\nmiddle\nchanged\n", contents
    assert_equal "patched\nmiddle\nlast\n", contents(original)

    write_project args, patches: ['copy.diff', 'first patch.diff']
    use_another_build 'reordered'
    assert_patch_failure(/Failed to apply patch/)
  end

  # A root lock must locate patches in a dependency's new source tree, not the old build.
  def test_lock_patch_relocation
    dep_archive = archive_source(@source, 'dependency.zip')
    wrapper = make_project name: 'wrapper'
    cmake_dir = File.join(wrapper.src_dir, 'cmake')
    FileUtils.mkdir_p cmake_dir
    FileUtils.cp File.join(@project.src_dir, 'first patch.diff'), cmake_dir
    FileUtils.cp File.join(@project.src_dir, 'second.diff'), File.join(cmake_dir, '${literal}.diff')
    wrapper.create_file 'CMakeLists.txt', <<~CMAKE
      cmake_minimum_required(VERSION 3.14...3.31)
      project(WrapperProject NONE)
      include("%{cpm_path}")
      if(NOT EXISTS "${CMAKE_SOURCE_DIR}/package-lock.cmake")
        CPMUsePackageLock(wrapper-lock.cmake)
      endif()
      if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/wrapper-lock.cmake")
        CPMGetPackage(dep)
      else()
        CPMAddPackage(
          NAME dep VERSION 1 UPDATE_DISCONNECTED TRUE
          URL "#{dep_archive}" PATCHES "cmake/first patch.diff" [=[cmake/${literal}.diff]=]
        )
      endif()
    CMAKE
    assert_success wrapper.configure
    assert_success wrapper.build('--target cpm-update-package-lock')

    wrapper_root = File.join(@project.src_dir, 'wrapper')
    FileUtils.mkdir wrapper_root
    FileUtils.mv wrapper.src_dir, File.join(wrapper_root, 'project')
    File.write File.join(wrapper_root, 'README'), "Wrapper fixture\n"
    wrapper_archive = archive_source(wrapper_root, 'wrapper.zip')
    @project.create_file 'CMakeLists.txt', <<~CMAKE
      cmake_minimum_required(VERSION 3.14...3.31)
      project(PatchLock NONE)
      include("%{cpm_path}")
      CPMUsePackageLock(package-lock.cmake)
      CPMAddPackage(NAME LockOwner VERSION 1 URL "#{wrapper_archive}" SOURCE_SUBDIR project)
    CMAKE
    assert_success @project.configure
    assert_success @project.build('--target cpm-update-package-lock')

    replay = make_project name: 'replay'
    %w[CMakeLists.txt package-lock.cmake].each do |file|
      FileUtils.cp File.join(@project.src_dir, file), replay.src_dir
    end
    FileUtils.mv @project.bin_dir, "#{@project.bin_dir}-old"

    ENV['CPM_SOURCE_CACHE'] = File.join(replay.src_dir, 'cache')
    2.times { assert_success replay.configure }
    assert_equal "patched\nmiddle\nlast\n", contents(replay.read_cache.packages.fetch('dep').src_dir)
  end

  # A later hunk fails after an earlier hunk in the same patch could apply.
  def test_conflict_does_not_change_previous_patch_and_can_be_retried
    write_project %(SOURCE_DIR "#{@source}")
    write_patch 'second.diff', 'intermediate', 'patched', "@@ -3 +3 @@\n-absent\n+changed\n"

    assert_patch_failure(/Failed to apply patch/)
    assert_equal "intermediate\nmiddle\nlast\n", contents(@source)
    assert_empty Dir.glob(File.join(@source, '*.rej'))

    write_patch 'second.diff', 'intermediate', 'patched'
    assert_success @project.configure
    assert_equal "patched\nmiddle\nlast\n", contents(@source)
  end

  # A local edit outside the patched paths is not a reason to reject the source.
  def test_stale_local_source_is_rejected_without_overwriting_files
    args = %(SOURCE_DIR "#{@source}")
    write_project args
    assert_success @project.configure
    File.write File.join(@source, 'unrelated.txt'), 'keep'
    assert_success @project.configure

    write_project args, patches: ['second.diff', 'first patch.diff']
    assert_patch_failure(/Patch list changed/)
    assert_equal "patched\nmiddle\nlast\n", contents(@source)

    write_project args
    File.binwrite File.join(@source, 'input.txt'), "old\nmiddle\nlast\n"
    assert_patch_failure(/Patched file 'input.txt' has changed/)
    assert_equal "old\nmiddle\nlast\n", contents(@source)
    assert_equal 'keep', File.read(File.join(@source, 'unrelated.txt'))
  end

  # Native patch may remove a deleted file or leave it empty. Both must stay unmodified.
  def test_created_and_deleted_paths_are_checked_on_reconfigure
    File.binwrite File.join(@source, 'removed.txt'), "remove me\n"
    File.binwrite File.join(@project.src_dir, 'files.diff'), <<~PATCH
      --- a/removed.txt
      +++ /dev/null
      @@ -1 +0,0 @@
      -remove me
      --- /dev/null
      +++ b/nested/created.txt
      @@ -0,0 +1 @@
      +created
    PATCH
    write_project %(SOURCE_DIR "#{@source}"), patches: ['first patch.diff', 'second.diff', 'files.diff']
    assert_success @project.configure
    assert_success @project.configure

    created = File.join(@source, 'nested', 'created.txt')
    assert_equal "created\n", File.binread(created)
    File.delete created
    assert_patch_failure(/Patched file 'nested\/created.txt' has changed/)
    File.binwrite created, "created\n"

    removed = File.join(@source, 'removed.txt')
    assert(!File.exist?(removed) || File.zero?(removed))
    FileUtils.rm_f removed
    FileUtils.mkdir_p removed
    assert_patch_failure(/Patched file 'removed.txt' has changed/)
  end

  private

  def archive_source(source, name)
    archive = File.join(@project.src_dir, name)
    _, error, status = Open3.capture3('cmake', '-E', 'tar', 'cf', archive, '--format=zip',
                                     '.', chdir: source)
    assert status.success?, error
    archive
  end

  def local_download_command
    %(DOWNLOAD_COMMAND "${CMAKE_COMMAND}" -E copy_directory "#{@source}" "<SOURCE_DIR>")
  end

  def write_project(args, patches: ['first patch.diff', 'second.diff'], before: '')
    File.write File.join(@project.src_dir, 'CMakeLists.txt'), <<~CMAKE
      cmake_minimum_required(VERSION 3.14...3.31)
      project(Patches NONE)
      include("#{TestLib::CPM_PATH}")
      #{before}
      CPMAddPackage(NAME dep #{args} PATCHES #{patches.map { |path| %("#{path}") }.join(' ')})
    CMAKE
  end

  def write_patch(path, before, after, extra = '', target: 'input.txt')
    patch = <<~PATCH
      --- a/#{target}
      +++ b/#{target}
      @@ -1 +1 @@
      -#{before}
      +#{after}
    PATCH
    File.binwrite File.join(@project.src_dir, path), patch + extra
  end

  def git(*args)
    output, error, status = Open3.capture3('git', '-C', @source, *args)
    assert status.success?, error
    output
  end

  def use_another_build(name)
    @project = Project.new(@project.src_dir, "#{@project.bin_dir}-#{name}")
  end

  def source_dir
    @project.read_cache.packages.fetch('dep').src_dir
  end

  def contents(dir = source_dir)
    File.binread File.join(dir, 'input.txt')
  end

  def assert_patch_failure(reason)
    result = @project.configure
    assert_failure result
    assert_match reason, result.err
  end
end
