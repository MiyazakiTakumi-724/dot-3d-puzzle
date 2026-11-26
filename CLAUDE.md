# CLAUDE.md

sprite stacking（輪切りのドット絵を重ねて3Dに見せる手法）の、ターン制の箱庭パズル「箱庭の鉄球（仮）」。Godot 4.7 / GDScript。Steamでのリリースを目指す。
開発者は1人で、ゲーム制作は初めて。ユーザーとのやり取りは日本語で行う。
アクションゲーム「灯りの瞳」（GitHub の MiyazakiTakumi-724/dot-3d-game）の描画・主人公・敵・小物・効果音・フォントを流用している。

## まず読むもの

- `docs/design.md`：ルール・ギミック・ステージのデータの形・操作。ここを正とする。【提案】はユーザーの承認がまだない。

## 現状（2026-11-27 試作1 ＋ 遊んでみての直し1回目）

- ステージ20面（`stages/01.json`〜`20.json`、6×6〜12×12）。1〜5面はやさしい練習、6面からだんだん難しく広く、自然な地形に。
  目標は「旗まで」「敵を全員倒す」。目標ターン数以内にクリアすると次が開く。星3つは最短の手数。
- ギミック：押し板・水晶・動く床・門（閉じるときに中にいるとやられる）・ワープ床・ジャンプ台・崩れる床・浮き足場（C で降りる）・木の箱・氷・鏡・水・はしご。幻の橋は消した。
- 敵：スライム・射手（回る見張りもある）・イノシシ。ダブルクリック・Tab でこれからの動きを出す（数字なし、かぶる所は赤、矢印は横にずらす）。
- ポイント（Z、画面の中央。新しいものが出る面ではじめに出す）とヒント（同じ面で2回続けて失敗するとボタンが出る、H）。
- はじめの画面（スタート・カスタム（準備中）・図鑑・設定）。図鑑は遊んだ面に出てきたもの。
- テストはGUTで58件、すべて通る（30秒ほど）。

## コマンド

```sh
./run_tests.sh                      # 全テスト（GUT、headless）
./run_tests.sh test_puzzle_state.gd # 1ファイルだけ
godot --headless -s tools/solve.gd          # 全ステージを解いて、最短の手数と目標ターン数の案を出す
godot --headless -s tools/solve.gd -- 04    # 1面だけ。手順も出す
```

- 画面の確認（クラウドでは `xvfb-run -a godot --path . --rendering-driver opengl3 ...`）：
  `godot --path . res://scenes/main.tscn -- --screenshot=out.png --stage=03 --moves=N,E,drop:S --angle=0.6`
  （`--select=0` 敵の動き、`--routes` 全員、`--far` 全体を見る、`--solve` 最短の手順でクリア、`--unlock` 全部開ける、`--frames=40`、
  `--menu`（`=stages`・`=codex`・`=settings`）はじめの画面、`--seen` 図鑑を全部見たことに、`--points` ポイント、`--hint` ヒントの窓）
- `tools/solve.gd -- 05 --write` は最短の手数・目標ターン数・最短の手順（solution）をステージの JSON に書く。広い面は数十秒かかるので、いくつかに分けて並べて走らせる。

## 構成

```
scripts/puzzle/  パズルのルール（RefCounted、描画に依存しない。単体テストできる）
  stage_data.gd      ステージの JSON の読み書き（to_dict と from_dict が往復する。後でステージを作るモードに使う）。kinds は図鑑の id
  puzzle_state.gd    局面と1ターンのルール（move・drop・ladder・descend → 敵が歩く → 射手が撃つ → 判定）。layer 0 は地面、1 は浮き足場。
                     箱（crates、積める）・氷・鏡・イノシシ・門に挟まる。events は描画用（z0・z1 は高さ）。preview は敵のこれから
  puzzle_solver.gd   幅優先で最短の手数を出す（親をたどって手順も出す）。par_for が目標ターン数。encode・decode・replay は手順の文字
  progress.gd        クリアの記録・図鑑で見たもの（seen）・設定（効果音・全画面）。user://progress.json。開いているステージ、星
  codex.gd           図鑑の一覧（id → 分類・名前・説明）
scripts/play/    遊ぶ画面（ルールを持って描くだけの薄い層）
  board.gd           地形（Terrain）・小物・主人公・敵・鉄球を置き、動きを見せる。入力は try_action / click
  board_overlay.gd   敵の動き・射手が次に撃つ所・弾・カーソルの下のマス・主人公の頭の上の印
  hud.gd             ステージの名前・目標・ターン数・操作・ポイントとヒントの窓（画面の中央）・クリアとやられたときの窓
  menus.gd           はじめの画面・ステージを選ぶ・図鑑（回る模型）・設定
  puzzle_props.gd    パズルだけの小物（旗・ワープ床・ジャンプ台・はしご・ひび・動く床・紙吹雪）
  main.gd            はじめの画面と遊ぶ画面の切りかえ、操作、カメラ、2回続けての失敗、画面の確認の引数
stages/          ステージのデータ（docs/design.md 6章）
scripts/render/ scripts/audio/ scripts/game/ scripts/rules/  アクションゲームから写したもの（Terrain・HeroModel・EnemyModels・Props など）。
                 なるべく書き換えない（書き換えたら、ここに書く）。stack_sprite.gd に view_extent（全体を見るときの描く範囲）を足した。
                 stack_camera.gd に key_turn（false で Q/E の回転をしない）を足した。
tests/           GUTのテスト
addons/gut/      GUT 9.5.0（アクションゲームと同じく gut_loader.gd の1行を直して 4.7 で動かしている）
```

## 決まりごと

- 新しいルール・ギミックは `scripts/puzzle/` に書き、先にGUTで失敗するテストを書いてから実装する（TDD）。
- ステージを足したり変えたら、`tools/solve.gd --write` で最短の手数（best）・目標ターン数（par = best + 25%、少なくとも+2）・手順（solution）を入れる。`tests/test_stages.gd` が確かめる。
- 新しいギミックは、ターン制で落ち着いて見られるパズルで本当に要るかを考えてから入れる（ユーザーの方針）。入れたら `Codex.ENTRIES` と、初めて出る面のポイントに説明を書く。
- ステージは正方形で、番号の順に広くなる（テストが確かめる）。
- 座標系・描画順・カメラの符号はアクションゲームと同じ（1マス16px、1段8px、ゲームの座標は320×180で2倍に描く）。
- コメントとコミットメッセージは日本語。UIの文字は日本語（UiText）。
- PRは作らず、作業用のブランチに積む。

## 進め方

ユーザーは開発を任せている。ゲームの方向やルールで迷ったときだけ、1つずつ、おすすめを付けて聞く。
