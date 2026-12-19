cmake_minimum_required(VERSION 3.14 FATAL_ERROR)

include(${CPM_PATH}/CPM.cmake)
include(${CPM_PATH}/testing.cmake)

cpm_is_git_tag_commit_hash("v1.2.3" RESULT)
assert_equal("0" ${RESULT})

cpm_is_git_tag_commit_hash("asio-1-12-1" RESULT)
assert_equal("0" ${RESULT})

# Randomly generated hashes
set(tag_sha256_lower "af50de47eaf6fcb6b2359d12325463e789ebd8928fed109392e8661ffc9b6e94")
set(tag_sha256_upper "DD60B699BDD33DC36112D882B847C32F7E68B58D9C63F9CC145433D418232A9F")
set(tag_sha256_mixed "B4fCEd1EACb2Be557EEDb3cF11dd2cF965CB895fB773c2E9c9Cd2E3Ac6E48a45")
string(SUBSTRING "${tag_sha256_lower}" 0 40 tag_sha1_lower)
string(SUBSTRING "${tag_sha256_lower}" 0 12 tag_sha_medium)
string(SUBSTRING "${tag_sha256_lower}" 0 7 tag_sha_short)
set(tag_date "20261219")

cpm_is_git_tag_commit_hash("${tag_sha256_lower}" RESULT)
assert_equal("1" ${RESULT})

cpm_is_git_tag_commit_hash("${tag_sha256_upper}" RESULT)
assert_equal("1" ${RESULT})

cpm_is_git_tag_commit_hash("${tag_sha256_mixed}" RESULT)
assert_equal("1" ${RESULT})

cpm_is_git_tag_commit_hash("${tag_sha1_lower}" RESULT)
assert_equal("1" ${RESULT})

cpm_is_git_tag_commit_hash("${tag_sha_medium}" RESULT)
assert_equal("1" ${RESULT})

cpm_is_git_tag_commit_hash("${tag_sha_short}" RESULT)
assert_equal("1" ${RESULT})

# Interpreting a date tag as a commit hash is an acceptable false positive for the purpose of
# deciding between full or shallow cloning
cpm_is_git_tag_commit_hash("${tag_date}" RESULT)
assert_equal("1" ${RESULT})

cpm_is_git_tag_commit_hash("${tag_sha256_lower}0" RESULT)
assert_equal("0" ${RESULT})
