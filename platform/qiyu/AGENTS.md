# Qiyu packaging instructions

- Before every Qiyu package build, query the latest `dsh-xiaozhi` version from `https://inside-verdaccio.yqcx.faw.cn` and compare it with `platform/qiyu/assets/dsh-xiaozhi.tgz`. If the registry has a newer version, pack it and replace the committed tarball before building. Report the registry version and bundled version.
- GitHub Actions must use the committed tarball and must not fetch `dsh-xiaozhi` from the internal registry. If the registry cannot be reached, report that freshness could not be checked; do not claim the bundled plugin is current.
- A plugin-only release does not by itself trigger a Qiyu repack. Existing installations may use the DSH plugin online update path; the next planned Qiyu build must still bundle the registry's latest version.
