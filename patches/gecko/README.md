# patches/gecko

Gecko 162.0向けパッチ25件（0001〜0018、0020〜0026。0019は欠番）とsm-nojit（`sm-nojit/`）。

適用手順:

```sh
sh scripts/fetch-gecko.sh 162.0 gecko
sh scripts/apply-gecko-patches.sh gecko
sh scripts/verify-gecko-patches.sh gecko
```

内訳は`README/components.md`、sm-nojitの詳細は`README/sm-nojit.md`と`sm-nojit/README.md`。

## ライセンス

このフォルダのパッチはMPL-2.0。全文はこのフォルダの`LICENSE`（リポジトリ直下の`LICENSE`と同じ）。パッチはGecko/SpiderMonkey（MPL-2.0）のファイルを改変するもので、改変ファイルもMPL-2.0である。Gecko本体は同梱せず、公式ソースを取得してパッチを当てる方式でも、取得したソースと改変ファイルのライセンスはMPL-2.0のまま変わらない。Geckoツリー内の他ライセンスのファイルは各自の表記を保つ。ファイル単位の区別と、バイナリ配布時のソース入手方法はリポジトリ直下の`NOTICE`に書く。
