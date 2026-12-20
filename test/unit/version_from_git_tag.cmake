cmake_minimum_required(VERSION 3.14 FATAL_ERROR)

include(${CPM_PATH}/CPM.cmake)
include(${CPM_PATH}/testing.cmake)

cpm_get_version_from_git_tag("1.2.3" VERSION)
assert_equal("1.2.3" ${VERSION})

cpm_get_version_from_git_tag("v1.2.3" VERSION)
assert_equal("1.2.3" ${VERSION})

cpm_get_version_from_git_tag("1.2.3-a" VERSION)
assert_equal("1.2.3" ${VERSION})

cpm_get_version_from_git_tag("v1.2.3-a" VERSION)
assert_equal("1.2.3" ${VERSION})

cpm_get_version_from_git_tag("v1.2.3release" VERSION)
assert_not_defined(VERSION)

cpm_get_version_from_git_tag("v1.2.3-abcdefghijklmnopqrstuvwxyz1234567" VERSION)
assert_equal("1.2.3" ${VERSION})

cpm_get_version_from_git_tag("asio-1-12-1" VERSION)
assert_not_defined(VERSION)

# Randomly generated hashes
set(tag_sha256_lower "af50de47eaf6fcb6b2359d12325463e789ebd8928fed109392e8661ffc9b6e94")
set(tag_sha256_upper "DD60B699BDD33DC36112D882B847C32F7E68B58D9C63F9CC145433D418232A9F")
set(tag_sha256_mixed "B4fCEd1EACb2Be557EEDb3cF11dd2cF965CB895fB773c2E9c9Cd2E3Ac6E48a45")
string(SUBSTRING "${tag_sha256_lower}" 0 40 tag_sha1_lower)
string(SUBSTRING "${tag_sha256_lower}" 0 12 tag_sha_medium)
string(SUBSTRING "${tag_sha256_lower}" 0 7 tag_sha_short)
set(tag_date "20261219")

cpm_get_version_from_git_tag("${tag_sha256_lower}" VERSION)
assert_equal("0" ${VERSION})

cpm_get_version_from_git_tag("${tag_sha256_upper}" VERSION)
assert_equal("0" ${VERSION})

cpm_get_version_from_git_tag("${tag_sha256_mixed}" VERSION)
assert_equal("0" ${VERSION})

cpm_get_version_from_git_tag("${tag_sha1_lower}" VERSION)
assert_equal("0" ${VERSION})

cpm_get_version_from_git_tag("${tag_sha_medium}" VERSION)
assert_not_defined(VERSION)

cpm_get_version_from_git_tag("${tag_sha_short}" VERSION)
assert_not_defined(VERSION)

cpm_get_version_from_git_tag("${tag_date}" VERSION)
assert_equal("${tag_date}" ${VERSION})

cpm_get_version_from_git_tag("${tag_sha256_lower}0" VERSION)
assert_not_defined(VERSION)

cpm_get_version_from_git_tag("0123456789012345678901234567890123456789" VERSION)
assert_equal("0" ${VERSION})
