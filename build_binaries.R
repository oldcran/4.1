targets <- c("openxlsx2", "encharter")

repo <- paste0("file:///", normalizePath("4.1", winslash = "/"))
bin_dir <- file.path("4.1", "bin", "windows", "contrib", "4.1")
src_dir <- file.path("4.1", "src", "contrib")

lib <- Sys.getenv("R_LIBS_USER")
dir.create(lib, recursive = TRUE, showWarnings = FALSE)
.libPaths(c(lib, .libPaths()))

src <- available.packages(contriburl = paste0(repo, "/src/contrib"),
                          type = "source", filters = "duplicates")
base <- rownames(installed.packages(priority = "base"))
deps <- tools::package_dependencies(targets, db = src,
                                    which = c("Depends", "Imports",
                                              "LinkingTo"),
                                    recursive = TRUE)
deps <- setdiff(unique(unlist(deps)), c("R", base, targets))

install.packages(deps, lib = lib, repos = repo, type = "binary")
stopifnot(all(deps %in% rownames(installed.packages(lib.loc = lib))))

unlink("build", recursive = TRUE)
dir.create("build")
build_dir <- normalizePath("build")

for (p in targets) {
  tarball <- list.files(src_dir, pattern = paste0("^", p, "_.*\\.tar\\.gz$"),
                        full.names = TRUE)
  stopifnot(length(tarball) == 1L)
  owd <- setwd(build_dir)
  status <- system2(file.path(R.home("bin"), "R"),
                    c("CMD", "INSTALL", "--build",
                      shQuote(normalizePath(file.path(owd, tarball)))))
  setwd(owd)
  stopifnot(status == 0L)
}

pattern <- paste0("^(", paste(targets, collapse = "|"), ")_.*\\.zip$")
built <- list.files(build_dir, pattern = pattern, full.names = TRUE)
stopifnot(length(built) == length(targets))

unlink(list.files(bin_dir, pattern = pattern, full.names = TRUE))
file.copy(built, bin_dir)
tools::write_PACKAGES(bin_dir, type = "win.binary")

new <- file.path(bin_dir, basename(built))
manifest <- read.csv("4.1/MANIFEST.csv", stringsAsFactors = FALSE)
manifest <- manifest[!grepl(paste0("^bin/windows/contrib/4.1/(",
                                   paste(targets, collapse = "|"), ")_"),
                            manifest$file), ]
rows <- data.frame(file = paste0("bin/windows/contrib/4.1/", basename(new)),
                   md5 = unname(tools::md5sum(new)),
                   status = "built",
                   stringsAsFactors = FALSE)
if ("sha256" %in% names(manifest)) {
  rows$sha256 <- NA_character_
  if (nzchar(Sys.which("sha256sum"))) {
    for (i in seq_along(new)) {
      out <- system2("sha256sum", shQuote(new[i]), stdout = TRUE)
      rows$sha256[i] <- strsplit(out, " ", fixed = TRUE)[[1L]][1L]
    }
  }
}
manifest <- rbind(manifest, rows)
write.csv(manifest, "4.1/MANIFEST.csv", row.names = FALSE)
