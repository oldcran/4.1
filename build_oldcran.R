archive <- "https://cran-archive.r-project.org"
rver <- "4.1"
out <- "."

# owner/repo or owner/repo@ref, DESCRIPTION is read from GitHub
mine <- c(
  "JanMarvin/openxlsx2",
  "JanMarvin/encharter",
  "JanMarvin/easeling",
  "JanMarvin/hmslite",
  "JanMarvin/msoc",
  "JanMarvin/oxview",
  "JanMarvin/readsas",
  "JanMarvin/readspss",
  "JanMarvin/spaghetti",
  "JanMarvin/odsx",
  "JanMarvin/V8n",
  "JanMarvin/diffr2"
)
extra <- c("rcmdcheck", "sessioninfo")

# current CRAN sources, shipped without binaries, archive versions are ignored
cran_src <- c("openxlsx2", "encharter")

args <- commandArgs(TRUE)
if (length(args) >= 1L) archive <- args[1L]
if (length(args) >= 2L) out <- args[2L]

options(timeout = 600, warn = 1)

bin_url <- paste0(archive, "/bin/windows/contrib/", rver)
bin_dir <- file.path(out, rver, "bin", "windows", "contrib", rver)
src_dir <- file.path(out, rver, "src", "contrib")
dir.create(bin_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(src_dir, recursive = TRUE, showWarnings = FALSE)

cran_url <- "https://cran.r-project.org/src/contrib"
bin <- available.packages(contriburl = bin_url, type = "win.binary",
                          filters = "duplicates", fields = "MD5sum")
cur <- available.packages(contriburl = cran_url, type = "source",
                          filters = "duplicates", fields = "MD5sum")
db <- bin

hard <- character()
soft <- character()
for (repo in mine) {
  ref <- if (grepl("@", repo, fixed = TRUE)) sub("^.*@", "", repo) else "HEAD"
  u <- paste0("https://raw.githubusercontent.com/", sub("@.*$", "", repo),
              "/", ref, "/DESCRIPTION")
  d <- read.dcf(url(u), fields = c("Depends", "Imports", "LinkingTo",
                                   "Suggests"))
  
  h <- d[1L, c("Depends", "Imports", "LinkingTo")]
  h <- unlist(strsplit(h[!is.na(h)], ","))
  hard <- c(hard, trimws(sub("\\(.*$", "", gsub("\\s+", " ", h))))
  
  s <- d[1L, "Suggests"]
  s <- unlist(strsplit(s[!is.na(s)], ","))
  soft <- c(soft, trimws(sub("\\(.*$", "", gsub("\\s+", " ", s))))
}

base <- rownames(installed.packages(priority = "base"))
top <- setdiff(unique(c(hard, soft, extra)), c("", "R", base, cran_src))

missing_top <- setdiff(top, rownames(db))
if (length(missing_top)) {
  warning("not in the archive, skipped: ", paste(missing_top, collapse = ", "))
}
top <- intersect(top, rownames(db))

deps <- tools::package_dependencies(top, db = db,
                                    which = c("Depends", "Imports",
                                              "LinkingTo"),
                                    recursive = TRUE)
pkgs <- setdiff(unique(c(top, unlist(deps))), c("R", base, cran_src))
missing_dep <- setdiff(pkgs, rownames(db))
if (length(missing_dep)) {
  warning("dependencies not in the archive, skipped: ",
          paste(missing_dep, collapse = ", "))
}
pkgs <- sort(intersect(pkgs, rownames(db)))

for (p in pkgs) {
  ver <- db[p, "Version"]
  
  zipfile <- paste0(p, "_", ver, ".zip")
  dest <- file.path(bin_dir, zipfile)
  if (!file.exists(dest)) {
    res <- tryCatch(
      download.file(paste0(bin_url, "/", zipfile), dest, mode = "wb",
                    quiet = TRUE),
      error = function(e) 1L, warning = function(w) 1L)
    if (res != 0L) {
      unlink(dest)
      warning("binary download failed: ", zipfile)
    }
  }
  
  tarfile <- paste0(p, "_", ver, ".tar.gz")
  dest <- file.path(src_dir, tarfile)
  if (!file.exists(dest)) {
    urls <- c(
      paste0("https://cran.r-project.org/src/contrib/", tarfile),
      paste0("https://cran.r-project.org/src/contrib/Archive/", p, "/",
             tarfile)
    )
    got <- FALSE
    for (u in urls) {
      res <- tryCatch(
        download.file(u, dest, mode = "wb", quiet = TRUE),
        error = function(e) 1L, warning = function(w) 1L)
      if (res == 0L) {
        got <- TRUE
        break
      }
      unlink(dest)
    }
    if (!got) warning("source download failed: ", tarfile)
  }
}

for (p in cran_src) {
  tarfile <- paste0(p, "_", cur[p, "Version"], ".tar.gz")
  download.file(paste0(cran_url, "/", tarfile), file.path(src_dir, tarfile),
                mode = "wb", quiet = TRUE)
}

keep_zip <- c(paste0(pkgs, "_", db[pkgs, "Version"], ".zip"),
              paste0(cran_src, "_", cur[cran_src, "Version"], ".zip"))
keep_tar <- c(paste0(pkgs, "_", db[pkgs, "Version"], ".tar.gz"),
              paste0(cran_src, "_", cur[cran_src, "Version"], ".tar.gz"))
all_zip <- list.files(bin_dir, pattern = "\\.zip$")
all_tar <- list.files(src_dir, pattern = "\\.tar\\.gz$")
unlink(file.path(bin_dir, setdiff(all_zip, keep_zip)))
unlink(file.path(src_dir, setdiff(all_tar, keep_tar)))

files <- c(list.files(bin_dir, pattern = "\\.zip$", full.names = TRUE),
           list.files(src_dir, pattern = "\\.tar\\.gz$", full.names = TRUE))
md5 <- unname(tools::md5sum(files))
status <- rep("unverified", length(files))
for (i in seq_along(files)) {
  f <- basename(files[i])
  p <- sub("_.*$", "", f)
  ver <- sub("\\.(zip|tar\\.gz)$", "", sub("^[^_]*_", "", f))
  ref <- NA_character_
  if (grepl("\\.zip$", f)) {
    if (p %in% rownames(bin) && bin[p, "Version"] == ver) {
      ref <- bin[p, "MD5sum"]
    }
  } else {
    if (p %in% rownames(cur) && cur[p, "Version"] == ver) {
      ref <- cur[p, "MD5sum"]
    }
  }
  if (!is.na(ref)) status[i] <- if (ref == md5[i]) "verified" else "MISMATCH"
}
manifest <- data.frame(file = substring(files, nchar(file.path(out, rver)) + 2L),
                       md5 = md5, status = status)
if (exists("sha256sum", envir = asNamespace("tools"))) {
  manifest$sha256 <- unname(tools::sha256sum(files))
}
write.csv(manifest, file.path(out, rver, "MANIFEST.csv"), row.names = FALSE)
if (any(status == "MISMATCH")) {
  stop("checksum mismatch: ",
       paste(basename(files[status == "MISMATCH"]), collapse = ", "))
}
message(sum(status == "verified"), " of ", length(files),
        " files verified against the upstream indices")

tools::write_PACKAGES(bin_dir, type = "win.binary")
tools::write_PACKAGES(src_dir, type = "source")
file.create(file.path(out, ".nojekyll"))

chk_bin <- available.packages(
  contriburl = paste0("file://", normalizePath(bin_dir)),
  type = "win.binary", filters = "duplicates")
chk_src <- available.packages(
  contriburl = paste0("file://", normalizePath(src_dir)),
  type = "source", filters = "duplicates")
files <- list.files(file.path(out, rver), recursive = TRUE, full.names = TRUE)
message(length(pkgs), " packages requested, ", nrow(chk_bin), " binaries, ",
        nrow(chk_src), " sources, ",
        round(sum(file.size(files)) / 1e6), " MB")
