// Original header for adb-for-arm64-official (not googletest code).
//
// Why: <ziparchive/zip_archive.h> includes <gtest/gtest_prod.h> (Android.bp exports
// libgtest_prod_headers) only to grant unit tests access via FRIEND_TEST. googletest is
// not on this project's allowlist and no tests are built, so the macro just has to expand
// to a valid friend declaration.
#pragma once

#define FRIEND_TEST(test_case_name, test_name) friend class test_case_name##_##test_name##_Test
