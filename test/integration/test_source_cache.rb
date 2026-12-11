require_relative './lib'

# Tests with source cache

class SourceCache < IntegrationTest
  def setup
    @cache_dir = File.join(cur_test_dir, 'cpmcache')
    ENV['CPM_SOURCE_CACHE'] = @cache_dir
  end

  def test_add_remove_dependency
    prj = make_project from_template: 'using-fibadder'

    ###################################
    # create
    prj.create_lists_from_default_template package: 'CPMAddPackage("gh:cpm-cmake/testpack-fibadder@1.0.0")'
    assert_success prj.configure

    @cache = prj.read_cache

    # fibadder - adder
    #          \ fibonacci - Format
    assert_equal 4, @cache.packages.size

    check_package_cache 'testpack-fibadder', '1.0.0', '09f7842b011cbec1a3f0fd96148e2bf03379a674'
    check_package_cache 'testpack-adder', '1.0.0', 'c94f79e9e90a1901b1add49bb735ffa4c6012d12'
    check_package_cache 'testpack-fibonacci', '2.0', 'b784884bb38f1ddcf656d78f4236e32fb7fe1273'
    check_package_cache 'Format.cmake', '1.0', 'b495581d96366ad13200a0154bc9d9c7d877aded'

    ###################################
    # add one package with a newer version
    prj.create_lists_from_default_template packages: [
      'CPMAddPackage("gh:cpm-cmake/testpack-adder@1.0.1")',
      'CPMAddPackage("gh:cpm-cmake/testpack-fibadder@1.0.0")',
    ]
    assert_success prj.configure

    @cache = prj.read_cache
    assert_equal 4, @cache.packages.size

    check_package_cache 'testpack-fibadder', '1.0.0', '09f7842b011cbec1a3f0fd96148e2bf03379a674'
    check_package_cache 'testpack-adder', '1.0.1', '83f320550c4b3bc86393c4cd211aab0fc182d8b5'
    check_package_cache 'testpack-fibonacci', '2.0', 'b784884bb38f1ddcf656d78f4236e32fb7fe1273'
    check_package_cache 'Format.cmake', '1.0', 'b495581d96366ad13200a0154bc9d9c7d877aded'
  end

  def test_second_project
    prj = make_project from_template: 'using-fibadder'
    prj.create_lists_from_default_template package: 'CPMAddPackage("gh:cpm-cmake/testpack-fibadder@1.1.0")'
    assert_success prj.configure

    @cache = prj.read_cache

    # fibadder - adder
    #          \ fibonacci - Format
    assert_equal 4, @cache.packages.size

    check_package_cache 'testpack-fibadder', '1.1.0', '4c1781123cb28fa1a020fe82ac4ac760380b9843'
    check_package_cache 'testpack-adder', '1.0.1', '83f320550c4b3bc86393c4cd211aab0fc182d8b5'
    check_package_cache 'testpack-fibonacci', '2.0', 'b784884bb38f1ddcf656d78f4236e32fb7fe1273'
    check_package_cache 'Format.cmake', '1.0', 'b495581d96366ad13200a0154bc9d9c7d877aded'
  end

  def test_cache_dir_contents
    num_subdirs = -> (name) { Dir["#{File.join(@cache_dir, name.downcase)}/*/"].size }
    assert_equal 2, num_subdirs.('testpack-fibadder')
    assert_equal 2, num_subdirs.('testpack-adder')
    assert_equal 1, num_subdirs.('testpack-fibonacci')
    assert_equal 1, num_subdirs.('Format.cmake')
  end

  def check_package_cache(name, ver, dir_sha1)
    package = @cache.packages[name]
    assert_not_nil package, name
    assert_equal ver, package.ver
    expected_parent_dir = File.join(@cache_dir, name.downcase)
    assert package.src_dir.start_with?(expected_parent_dir), "#{package.src_dir} must be in #{expected_parent_dir}"

    # The hash has been shortened by cpm_get_shortest_hash. The following
    # should hold:
    # - The short hash should be a prefix of the input hash
    # - There should be a file ".../${short_hash}.hash" which matches the full hash
    short_hash = File.basename(package.src_dir)
    assert dir_sha1.start_with?(short_hash), "short_hash should be a prefix of dir_sha1"

    # Check that the full hash is stored in the .hash file
    hash_file = "#{package.src_dir}.hash"
    assert File.exist?(hash_file), "Hash file #{hash_file} should exist"
    assert_equal dir_sha1, File.read(hash_file), "Hash file should contain the full original hash"

    # A completed download is marked as such
    assert File.exist?("#{package.src_dir}.download"), "Download marker for #{name} should exist"
  end
end
