test_that("package_info, loaded", {
  descs <- readRDS("fixtures/devtools-deps.rda")
  alldsc <- readRDS("fixtures/descs.rda")
  exp <- readRDS(paste0("fixtures/devtools-info-", .Platform$OS.type, ".rda"))

  local_mocked_bindings(loaded_packages = function() descs)
  local_mocked_bindings(pkg_desc = function(x, ...) alldsc[[x]])
  local_mocked_bindings(pkg_lib_paths = function() levels(exp$library))

  pi <- package_info()
  expect_identical(pi, exp)
})

test_that("package_info, dependent", {
  descs <- readRDS("fixtures/devtools-deps.rda")
  alldsc <- readRDS("fixtures/descs.rda")
  exp <- readRDS(paste0("fixtures/devtools-info-", .Platform$OS.type, ".rda"))

  local_mocked_bindings(dependent_packages = function(...) descs)
  local_mocked_bindings(pkg_desc = function(x, ...) alldsc[[x]])
  local_mocked_bindings(pkg_lib_paths = function() levels(exp$library))

  pi <- package_info("devtools")
  expect_identical(pi, exp)
})

test_that("pkg_date", {
  crayon <- readRDS("fixtures/descs.rda")$crayon
  expect_equal(pkg_date(crayon), "2016-06-28")

  crayon$`Date/Publication` <- NULL
  expect_equal(pkg_date(crayon), "2016-06-29")

  crayon$`Built` <- NULL
  expect_identical(pkg_date(crayon), NA_character_)
})

test_that("pkg_source", {
  descs <- readRDS("fixtures/descs.rda")

  expect_identical(
    pkg_source(descs$debugme),
    "Github (gaborcsardi/debugme@df8295a75f8e26bec90386beb1c82b529427029f)"
  )

  expect_identical(pkg_source(descs$curl), "CRAN (R 3.3.3)")

  biobase <- readRDS("fixtures/biobase.rda")
  expect_identical(pkg_source(biobase), "Bioconductor")

  memoise <- readRDS("fixtures/memoise.rda")
  expect_identical(pkg_source(memoise), "CRAN (R 3.3.3)")
})

test_that("pkg_source edge case, remote repo, but no RemoteSha", {
  desc <- readRDS("fixtures/no-sha.rda")
  expect_identical(pkg_source(desc), "github (r-pkgs/desc)")
})

test_that("pkg_source edge case, remote repo, no RemoteRepo", {
  desc <- readRDS("fixtures/no-remote-repo.rda")
  expect_identical(pkg_source(desc), "github")
})

test_that("pkg_md5_stored", {
  md5 <- pkg_md5_stored("fixtures")
  exp <- c(
    `libs/i386/fansi.dll` = "7b96ab4bf019b0cfed86425634d640e8",
    `libs/x64/fansi.dll` = "6503170d698e5a7916bf2457edc5de8d"
  )
  expect_identical(md5, exp)
})

test_that("pkg_md5_disk", {
  dir.create(tmp <- tempfile())
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  dir.create(file.path(tmp, "libs"))
  dir.create(file.path(tmp, "libs", "i386"))
  dir.create(file.path(tmp, "libs", "x64"))
  dir.create(file.path(tmp, "dlls"))
  writeBin(charToRaw("foo\n"), con = file.path(tmp, "libs", "i386", "foo.dll"))
  writeBin(charToRaw("bar\n"), con = file.path(tmp, "libs", "x64", "foo.dll"))
  writeBin(charToRaw("baz\n"), con = file.path(tmp, "dlls", "baz.dll"))
  md5 <- pkg_md5_disk(tmp)

  exp <- c(
    `dlls/baz.dll` = "258622b1688250cb619f3c9ccaefb7eb",
    `libs/i386/foo.dll` = "d3b07384d113edec49eaa6238ad5ff00",
    `libs/x64/foo.dll` = "c157a79031e1c40f85931829bc5fc552"
  )
  expect_identical(md5, exp)
})

test_that("pkg_md5ok_dlls checks dlls outside libs", {
  skip_if_not(.Platform$OS.type == "windows")

  dir.create(tmp <- tempfile())
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  dir.create(file.path(tmp, "Meta"))
  dir.create(file.path(tmp, "libs", "x64"), recursive = TRUE)
  dir.create(file.path(tmp, "dlls"))

  dll1 <- file.path(tmp, "libs", "x64", "foo.dll")
  dll2 <- file.path(tmp, "dlls", "bar.dll")
  writeBin(charToRaw("foo\n"), con = dll1)
  writeBin(charToRaw("bar\n"), con = dll2)

  writeLines(
    c(
      paste0(unname(tools::md5sum(dll1)), " *libs/x64/foo.dll"),
      paste0(unname(tools::md5sum(dll2)), " *dlls/bar.dll")
    ),
    file.path(tmp, "MD5")
  )

  desc <- structure(
    list(Package = "testpkg"),
    class = "packageDescription",
    file = file.path(tmp, "Meta", "package.rds")
  )

  expect_true(pkg_md5ok_dlls(desc))

  # Also works when there is no libs/ directory at all
  unlink(file.path(tmp, "libs"), recursive = TRUE)
  writeLines(
    paste0(unname(tools::md5sum(dll2)), " *dlls/bar.dll"),
    file.path(tmp, "MD5")
  )
  expect_true(pkg_md5ok_dlls(desc))

  # Detects mismatch for dll outside libs/
  writeLines(
    "00000000000000000000000000000000 *dlls/bar.dll",
    file.path(tmp, "MD5")
  )
  expect_false(pkg_md5ok_dlls(desc))
})

test_that("print.packages_info", {
  info <- readRDS(paste0("fixtures/devtools-info-", .Platform$OS.type, ".rda"))
  expect_output(
    print(info),
    "package    * version     date (UTC) lib source",
    fixed = TRUE
  )
})

test_that("print.packages_info ignores max.print", {
  info <- readRDS(paste0("fixtures/devtools-info-", .Platform$OS.type, ".rda"))
  withr::local_options(list(max.print = 1))
  out <- capture_output(print(info))
  out <- tail(strsplit(out, split = "\r?\n")[[1]], -1)
  expect_length(out, nrow(info) + 3)
})
