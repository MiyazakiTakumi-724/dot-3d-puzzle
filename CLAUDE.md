# CLAUDE.md

sprite stacking（輪切りのドット絵を重ねて3Dに見せる手法）の、ターン制の箱庭パズル「箱庭の鉄球（仮）」。Godot 4.7 / GDScript。Steamでのリリースを目指す。
開発者は1人で、ゲーム制作は初めて。ユーザーとのやり取りは日本語で行う。
アクションゲーム「灯りの瞳」（GitHub の MiyazakiTakumi-724/dot-3d-game）の描画・主人公・敵・小物・効果音・フォントを流用している。

## まず読むもの

- `docs/design.md`：ルール・ギミック・ステージのデータの形・操作。ここを正とする。【提案】はユーザーの承認がまだない。

## 現状（2026-11-27 試作1）

- ステージ10面（`stages/01.json`〜`10.json`、6×6〜10×10）。目標は「旗まで」「敵を全員倒す」。目標ターン数以内にクリアすると次が開く。星3つは最短の手数。
- ギミック：押し板・水晶（射手の弾で切りかわる）・動く床・門・ワープ床・ジャンプ台・幻の橋（カメラの向き）・崩れる床・はしご（そのステージだけの道具）。
- 敵：スライム（決まった通り道、ふさがると引き返す）・射手（決まったターンごとに撃つ、回る見張りもある）。クリック・Tab でこれからの動きを出す。
- テストはGUTで40件、すべて通る（ステージを全部解くので30秒ほど）。

## コマンド

```sh
./run_tests.sh                      # 全テスト（GUT、headless）
./run_tests.sh test_puzzle_state.gd # 1ファイルだけ
godot --headless -s tools/solve.gd          # 全ステージを解いて、最短の手数と目標ターン数の案を出す
godot --headless -s tools/solve.gd -- 04    # 1面だけ。手順も出す
```

- 画面の確認（クラウドでは `xvfb-run -a godot --path . --rendering-driver opengl3 ...`）：
  `godot --path . res://scenes/main.tscn -- --screenshot=out.png --stage=03 --moves=N,E,drop:S --angle=0.6`
  （`--select=0` 敵の動き、`--routes` 全員、`--far` 全体を見る、`--solve` 最短の手順でクリア、`--unlock` 全部開ける、`--frames=40`）

## 構成

```
scripts/puzzle/  パズルのルール（RefCounted、描画に依存しない。単体テストできる）
  stage_data.gd      ステージの JSON の読み書き（to_dict と from_dict が往復する。後でステージを作るモードに使う）
  puzzle_state.gd    局面と1ターンのルール（move・drop・ladder → 敵が歩く → 射手が撃つ → 判定）。events は描画用。preview は敵のこれから
  puzzle_solver.gd   幅優先で最短の手数を出す（カメラは自由なので幻の橋はいつでも渡れるとみなす）。par_for が目標ターン数
  progress.gd        クリアの記録（user://progress.json）、開いているステージ、星
scripts/play/    遊ぶ画面（ルールを持って描くだけの薄い層）
  board.gd           地形（Terrain）・小物・主人公・敵・鉄球を置き、動きを見せる。入力は try_action / click
  board_overlay.gd   敵の動き・射手が次に撃つ所・弾・カーソルの下のマス・主人公の頭の上の印
  hud.gd             ステージの名前・目標・ターン数・ヒント・クリアとやられたときの窓
  puzzle_props.gd    パズルだけの小物（旗・ワープ床・ジャンプ台・はしご・ひび・動く床・紙吹雪）
  main.gd            ステージを選ぶ画面と遊ぶ画面の切りかえ、操作、カメラ、画面の確認の引数
stages/          ステージのデータ（docs/design.md 6章）
scripts/render/ scripts/audio/ scripts/game/ scripts/rules/  アクションゲームから写したもの（Terrain・HeroModel・EnemyModels・Props など）。
                 なるべく書き換えない（書き換えたら、ここに書く）。stack_sprite.gd に view_extent（全体を見るときの描く範囲）を足した。
tests/           GUTのテスト
addons/gut/      GUT 9.5.0（アクションゲームと同じく gut_loader.gd の1行を直して 4.7 で動かしている）
```

## 決まりごと

- 新しいルール・ギミックは `scripts/puzzle/` に書き、先にGUTで失敗するテストを書いてから実装する（TDD）。
- ステージを足したり変えたら、`tools/solve.gd` で最短の手数（best）と目標ターン数（par = best + 25%、少なくとも+2）を入れる。`tests/test_stages.gd` が確かめる。
- ステージは正方形で、番号の順に広くなる（テストが確かめる）。
- 座標系・描画順・カメラの符号はアクションゲームと同じ（1マス16px、1段8px、ゲームの座標は320×180で2倍に描く）。
- コメントとコミットメッセージは日本語。UIの文字は日本語（UiText）。
- PRは作らず、作業用のブランチに積む。

## 進め方

ユーザーは開発を任せている。ゲームの方向やルールで迷ったときだけ、1つずつ、おすすめを付けて聞く。
