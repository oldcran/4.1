# oldcran

A static, CRAN-like repository holding the R 4.1 Windows binaries (and matching sources) needed by my packages' CI. It is served by GitHub Pages, so `install.packages()` and pak accept it as a normal CRAN.

## Create it

1. Create the repository `oldcran/oldcran.github.io` and copy `build_oldcran.R` into it.
2. Edit `mine` (GitHub packages whose DESCRIPTION is read) and `extra` at the top of the script.
3. Run in the repository root:

   ```
   Rscript build_oldcran.R
   ```

   This reads `Depends`, `Imports`, `LinkingTo` and `Suggests` of every package in `mine`, resolves hard dependencies recursively against the archive, downloads the binaries (`bin/windows/contrib/4.1`), fetches the sources of the same versions from cran.r-project.org (`src/contrib`), and writes the `PACKAGES` indices. The archive has no source index, so only packages with a binary there are resolved. Packages listed in `cran_src` (openxlsx2, encharter) are added as current CRAN sources only, since no 4.1 binaries exist for them. Anything else is reported as a warning and skipped.
4. Commit and push the result, then enable Pages (Settings > Pages > Deploy from branch > `main`, `/ (root)`).

The repository URL is then `https://oldcran.github.io/4.1`.

Another R version works the same way: set `rver` and run again. The output goes to its own `<rver>/` directory.

## Use in GitHub Actions

Set the mirror per matrix entry and pass it to `setup-r`:

```yaml
          - {os: windows-latest, r: '4.1', cran: 'https://oldcran.github.io/4.1'}
```

```yaml
      - uses: r-lib/actions/setup-r@v2
        with:
          r-version: ${{ matrix.config.r }}
          http-user-agent: ${{ matrix.config.http-user-agent }}
          cran: ${{ matrix.config.cran }}
```

The two Rprofile.site steps are no longer needed. If the 4.1 job still resolves from the wrong place, add `use-public-rspm: false` there.

## Checksums

Before the indices are written, every file is hashed and compared with the MD5sum in the upstream `PACKAGES` index: the archive's binary index for the zips, and the current cran.r-project.org source index for the tarballs. A mismatch stops the script. The result for each file is written to `4.1/MANIFEST.csv` (`verified`, or `unverified` when upstream publishes no checksum for that file, such as sources from CRAN's `Archive/`). The file also carries a sha256 column if your R has `tools::sha256sum` (R 4.5 and newer).

## Binaries for openxlsx2 and encharter

These two exist as source only. The workflow `.github/workflows/build-binaries.yaml` builds their R 4.1 Windows binaries from the sources in `4.1/src/contrib`, using the other binaries in this repository for the dependencies. It then replaces the zips in `4.1/bin/windows/contrib/4.1`, rewrites the `PACKAGES` index and updates `MANIFEST.csv` with status `built`, and commits the result.

It runs by hand (Actions > build-binaries > Run workflow) and whenever a new openxlsx2 or encharter source tarball is pushed. After rerunning `build_oldcran.R` for a new CRAN version, push and let the workflow run. Until it finishes, the new version is available as source only.

## Update

Add the new package to `mine` or `extra`, rerun the script and commit. Existing files are not downloaded again. The repository is a frozen snapshot, so rerun it only when a dependency is added.

## Notes

- Without Pages, `https://raw.githubusercontent.com/oldcran/oldcran.github.io/main/4.1` also works as a repository URL.
- GitHub limits a Pages site to 1 GB. The script prints the total size at the end.