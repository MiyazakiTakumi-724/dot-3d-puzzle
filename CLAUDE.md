# CLAUDE.md

sprite stacking（輪切りのドット絵を重ねて3Dに見せる手法）の、ターン制の箱庭パズル「灯りの瞳 箱庭外伝」（2026-11-27 にユーザーが決めた名前。前は「箱庭の鉄球（仮）」）。Godot 4.7 / GDScript。Steamでのリリースを目指す。
開発者は1人で、ゲーム制作は初めて。ユーザーとのやり取りは日本語で行う。
アクションゲーム「灯りの瞳」（GitHub の MiyazakiTakumi-724/dot-3d-game）の描画・主人公・敵・小物・効果音・フォントを流用している。

## まず読むもの

- `docs/design.md`：ルール・ギミック・ステージのデータの形・操作。ここを正とする。【提案】はユーザーの承認がまだない。

## 現状（2026-11-27 試作1 ＋ 遊んでみての直し4回 ＋ 2026-11-29 桜井さんの原則でのレビューの直し ＋ 2026-12-05 全マップの作り直し ＋ 2026-12-22 ステージの見直し）

- 地方（`Regions`）：5地方×10面。地方1「はじまりの草原」（`stages/01`〜`10`）・地方2「見張りの丘」（`11`〜`20`）・地方3「霧の森」（`21`〜`30`）・
  地方4「溶岩の谷」（`31`〜`40`）・地方5「闇の塔」（`41`〜`50`）。10面ごとにぬし（10 大イノシシ・20 塔の射手長・30 霧の大狼・40 溶岩の大ガメ・50 闇の王の影）。
  裏ステージは `stages/hidden/`（地方ごとに2つ、記憶のかけら5つ・10個で開く）。`stages/later/` は前に取っておいた面の元（27・48 に使った。読み込まない）。
  50面をクリアすると終わりの言葉（`Memories.ENDING`、はじめの画面の ending のページ）。
- どの本編の面にも記憶のかけら（道具の shard、寄り道の先）。持ち帰った数だけ瞳の記憶（`Memories`、地方ごとに10）が戻る。
- ギミック：押し板・水晶・動く床・門・ワープ床・ジャンプ台・崩れる床・浮き足場・木の箱・氷・鏡・水・はしご・坂・磁石・縄・予備の鉄球。
- 敵：スライム・射手・イノシシ・狼（追ってくる）・溶岩ガメ（`turtle`。歩いて離れたマスが1段高い岩になる。`PuzzleState.cooled`）・影（主人公の動きをまねる。`mirror` で逆）、
  ぬし（`boss: true`、体力。鉄球ははね返って手元に戻る。狼と影のぬしは `dens` の場所へ、大ガメは `paths` の次の道へ移る）。射手の頭の上の丸で撃つまでのターン。
- 浮き足場の下の物はふちの線だけ見える（`PlatformGhost`）。門と仕掛けのつながりは点線（右クリック・ダブルクリック・Tab。クリックは待たずにすぐ動く）。ホイール長押しで自由に見る。E で操作の説明。
- はじめの画面（はじめる／つづき（N面）・ステージを選ぶ・カスタム・図鑑・設定。重ねると下に1行の説明）。基本ルールはステージを選ぶ画面のボタンから。図鑑は敵・ギミック・地形・アイテムのタブ。
- 2026-11-29 の桜井さんの原則でのレビューの直し（レビューは `/mnt/project-files/reviews/puzzle-game-sakurai-review.md`、design.md 1・7・8・10・11章）：
  - 詰まったとき（`StuckHelp`）：2回続けて失敗・自分で4回やり直す・その面で3分で、ヒントとお手本（最短の手順を動かして見せる。`main.start_demo`）のボタン。
    ターン切れのあと続ける案は、ユーザーが「今のまま」を選んだので入れない（ターン切れは負けのまま）。
  - ポイントとヒントは画面の下の帯。1〜4面のポイントを短く。地方3〜5の全部の面にヒント。
  - どの面も、どの向きに回しても陸が収まる一番大きい大きさ（`ViewFit`）。ホイールで寄る。主人公が上下の文字の下に入りそうなときだけ画面をずらす（`main._hero_nudge`）。
  - 手ごたえ：当たった瞬間に止める・火花・白く光って飛んで消える・「まとめて倒した！」（`board._burst`、アクションゲームの HitSpark・DefeatFx・flash.gdshader）。
  - 星の線（右上の3行目「★★★は Nターンまで」、`Progress.star_goal`）、クリアの星は1つずつ、最短なら「最短！」。
  - 歩けないとコツンと音、はじめの3回は理由（`PuzzleState.block_reason`、`board.blocked`・`hud.say`）。
  - メニューと窓はキーとパッドで選べる（`PuzzleHud.focusable`・`menus._focus_page`）。キーの割り当て（`KeyBinds`、設定の「キーの割り当て」、settings.json の keys）とゲームパッド（本物では確かめていない）。
  - 射手の頭の上の丸は、今のターンの丸を大きく（色が分かりにくい人のため）。
- カスタム：作る画面（`StageEditor`・`StageEdit`）・ためしてクリアしたターン数が最短・`user://custom/` に保存・一覧。
  作る画面はカメラが止まる。名前・広さ・目標は「設定」の窓、置いた物はダブルクリックで動き・つながり・向きを決める（右の欄）。右クリックで消す。
  ためせない（`StageEdit.problem`）・決めていない所の注意（`warnings`）。ためす中は Esc で作る画面へ。
- BGM（`Bgm`・`BgmSynth`）：コードで作る9曲（title・地方ごとの grass・hill・mist・lava・tower・boss・最後のぬしの last・終わりの ending）。
  遅い PC で重くならないよう、`tools/bgm_render.gd` で WAV にして ffmpeg で `audio/bgm/*.ogg`（.import で loop=true）にしてある。曲を変えたら作り直す。設定で大きさ。
- 描く速さ（4回目の直し）：輪切りを1枚の絵（`VoxelModel.atlas()`）にまとめて、描く回数を減らした（遅い PC で遊ぶ画面がスローになっていた）。
- クリックするマス：カーソルの下に見えている物（崖の横の面・木・敵）のマスを選ぶ（`board.cell_under`。上の面だけ見ていたので、ずれていた）。
  遊ぶときは `board.aim_cell`：主人公の体は数えず、そこで何もできなければ、上の面にカーソルが入っている行動できるマス（自分・となり・縄の先）にする
  （主人公の頭や遠くの木に隠れたとなりのマスを指せる。2026-11-29）。
- 作る画面の道具は、地面・ギミック・敵・道具・主人公と旗のタブに分け、アイコン（`ToolIcons`、模型から作る）を付けた。指しているマスは枠と薄い色で出る。
- 全画面 1920×1080 がはじめ（F11）。ウィンドウにすると、画面に収まる一番大きい 640×360 の整数倍で真ん中に置く（`WindowFit`）。
  Godot エディタの「ゲーム」タブの中で動いているとき（F5 の初めの設定、`Engine.is_embedded_in_editor()`）は全画面にできないので、
  切りかえず、設定のページに注意を出す（`main.can_change_window`）。画面が勝手に消えないのを止める設定は切ってある（keep_screen_on=false）。
- エディタの警告（GDScript の warning）は0件にしてある。整数の割り算の警告だけは、わざとなので project.godot で切ってある。
  確かめ方：全部の警告を「エラー」にした override.cfg を置いて、`godot --headless --check-only --script res://<file>` を1つずつ（終わったら override.cfg を消す）。
- 図鑑の説明は、長いとホイールで送れる。ボタンに重ねると見られて、クリックで選ぶとボタンから外れてもそのまま（`pick_codex`）。
- 2026-12-05：PC のフォルダで Antigravity が足したもの（動きの予告・光と影・設定の速さ／画質／カメラの感度・カメラのキー 1/2 とボタン・Q で真下へ落とす・
  HUD のボタン・地方のはじめの言葉・2つ先まで開く・start_ladders/start_ropes・作る画面のやり直し・詰みのヒント）を取り込んだ（37ff350）。
  甲虫を溶岩ガメに入れかえ（ユーザーが選んだ）、ユーザーのマップ設計の考え方（`docs/stage-design-principles.md`）に沿って本編50面と裏10面を作り直した。
  作り方は `tools/stage_gen/`（下の「ステージを作る」）。
- 2026-12-22 の見直し（design.md 12章）：置いた物が効いていない面・四角く平らな面を作り直した。動く床は26面で初めて出る。PC のフォルダの 2026-12-10〜11 の編集も取り込んだ。川の箱が沈まない不具合（水のマスに高さがなかった）を直した。
  面を足す・変えるときは `tools/stage_gen/fast.py --review NN` で、置いた物が全部効いているかを確かめる。
- 2026-12-24：Steam に出す準備（`docs/steam-release.md`・`docs/steam-store-draft.md`、design.md 13章）。実績18個、記録と設定の分け、背景（`Backdrop`）、
  全体を見る大きさの直し、はじめの画面、アイコン、書き出しの設定。英語対応と体験版は発売の直前まで作らない（ユーザーの決定）。
  実績を足す・変えるときは `Achievements.LIST` と `docs/steam-release.md` の表をいっしょに直す。
- 2026-12-24：アクションゲームの新しい模型と動き（dot-3d-game の e5861a1、向こうの `2026-12-23-models-and-motion.md`）を入れた（design.md 14章）。
  主人公・敵・ぬしは `VoxelGrid`（形の台）と `Figure`（人の骨組み）で作り、姿の名前で動く。`VoxelGrid` の模型は `voxels()` が空なので、`count()`・`get_voxel()`・`body()`（色のある所の高さと幅）を使う。
  敵の姿は `board.enemy_pose`（歩く4コマ・射手は撃つ前のターンに弓を引く・ぬしの痛い姿）。姿は面に入ってから1フレームに1つずつ作る（`_queue_poses`）。
  模型の一覧の絵は `xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/model_sheet.gd -- --set=enemies --only=turtle,boss_turtle --out=/tmp/a.png --zoom=3`（set は enemies・hero・terrain・props）。
- 2026-12-24：デバッグとやりこみ（design.md 15章）。挑戦（`Challenges`、`stages/meta/challenges.json`）・試練の箱庭20面（`stages/trial/`、`Regions.TRIALS`。`all_ids()` には入らない）・
  勝ち抜き（`Marathon`、main の mode "run"）・鉄球の見た目と達成率と称号（`Extras`）・遊んだ記録（`Progress.stats`）。はじめの画面の「やりこみ」（menus の extra、タブは `extra_tab`）。
  面やルールを変えたら `tools/stage_gen/challenge.py`（挑戦を解き直して書く。`--options 12` でその面でできる条件の一覧）と `trial.py`（試練の手数・名前・ヒント）も走らせる。
  `board.move_log`（はじめからの手）で挑戦を判定するので、戻す・やり直すで局面といっしょに戻す（`_with_log`）。実績は27個。
- テストはGUTで231件、すべて通る（30秒ほど）。

## コマンド

```sh
./run_tests.sh                      # 全テスト（GUT、headless）
./run_tests.sh test_puzzle_state.gd # 1ファイルだけ
godot --headless -s tools/solve.gd          # 全ステージを解いて、最短の手数と目標ターン数の案を出す
godot --headless -s tools/solve.gd -- 04    # 1面だけ。手順も出す（記憶のかけらを取る最短も）
godot --headless -s tools/solve.gd -- --dir=hidden   # 裏ステージ
godot --headless -s tools/solve.gd -- 16 --shard-only --write --max=8000000   # かけらの手順だけ（広い面。1局面でおよそ1〜2KB使う）
godot --headless -s tools/bgm_render.gd -- <WAV の置き場>   # BGM を WAV に（ffmpeg -c:a libvorbis -q:a 5 で audio/bgm/*.ogg に）
./tools/store_images.sh /tmp/store          # ストアの画像を全部作り直す（模型や背景を変えたら）
godot --headless --export-release Windows   # 書き出し（先に mkdir -p build/windows）
```

- 画面の確認（クラウドでは `xvfb-run -a godot --path . --rendering-driver opengl3 ...`）：
  `godot --path . res://scenes/main.tscn -- --screenshot=out.png --stage=03 --moves=N,E,drop:S --angle=0.6`
  （`--near` 寄った大きさ、`--clean` 文字と印を消す（ストアの画像用）、`--select=0` 敵の動き、`--routes` 全員、`--far` 全体を見る、`--solve` 最短の手順でクリア、`--unlock` 全部開ける、`--frames=40`、
  `--menu`（`=stages`・`=memories`・`=custom`・`=codex`・`=settings`・`=ending` 終わりの言葉）はじめの画面、`--codex=turtle`（`:20` で説明を送る）図鑑のその項目、`--embedded` エディタの中で動いているときの設定の注意、`--seen` 図鑑を全部見たことに、`--extra=0` やりこみのタブ（0〜3）、`--challenge=12` 挑戦を先頭から12個達成したことに（ほかの引数より前に）、`--run=boss:1` 勝ち抜きで1回失敗したところ、`--ball=ball_meteor` 鉄球の見た目、`--solve=challenge` 挑戦の手順でクリア、`--stage=trial/01` 試練、`--points` ポイント、`--controls` 操作、`--hint` ヒントの窓、
  `--help-ready` ヒントとお手本のボタンが出たところ、`--demo=3` お手本の3手目、`--demo-end` お手本おわりの窓、`--bump=E` 歩けない向きへ押したところ、
  `--late=20` で `--solve` の最後の1手を20フレームあとに（倒した瞬間を写す。`--frames=29` など）、`--menu=keys` キーの割り当て、
  `--edit` 作る画面（`=settings` 設定の窓・`=link` 押し板のつなぎ先・`=warn` 注意の窓・`=hover` 指しているマス・`=enemies` 敵のタブ。ふつうはスライムの道を決めているところ）、`--stage=hidden/1a` 裏ステージ、`--region=1` ステージを選ぶ画面と瞳の記憶で見る地方（0 から）
- `tools/solve.gd -- 05 --write` は最短の手数・目標ターン数・最短の手順（solution）と、かけらを取る最短の手順（shard_solution）をステージの JSON に書く。
  広い面は数十秒〜数分かかるので、いくつかに分けて並べて走らせる（このマシンは記憶が15GBなので、並べるのは2つまで）。
  状態が300万を超えると止まって「解けない」と出るので、そのときは面をせまくする（島の外を増やす・降りられない深い谷にするなど）。
  敵の道の長さ・影の位置・置ける鉄球のマスの数がかけ算で効くので、広い面も歩ける所を30〜50マスくらいにしている。
- ステージを作る（`tools/stage_gen/`、2026-12-05）：`r1.py`〜`r5.py`・`hidden.py` が地方ごとの地図（heights と objects の文字の行、entities）を持つ。
  `tools/stage_gen/run.sh r3 24` で JSON を書いて解く（`bg.sh` は結果を /tmp/claude-0/bg_<id>.txt に書く。長い面向け）。
  `tune.py`（敵の置き場所を試す）・`shardpick.py`（かけらの寄り道が +2〜+4 になる場所を探す）・`route.py`（解の通り道）・`batch_solve.gd`（候補をまとめて解く）。
  JSON を手で直したときは、そのファイルも直しておく（次に run.sh を走らせると上書きされる）。
  2026-12-22 に足したもの（`tools/stage_gen/` の中で走らせる）：`fastsolve.cpp`（ルールを C++ に写した速い解く道具。ルールを変えたらこちらも直し、`fast.py --verify` で全部の面が GDScript と合うか確かめる）・
  `fast.py --review 23`（置いた物を1つずつ外した手数。変わらない物は効いていない）・`evolve.py 23 --seed 1 --sec 120 --top 2`（`evolve_specs.py` の条件で地図を育てる。/tmp/evo に出る）・
  `adopt.py 23 <json>`（地方のファイルに入れる。そのあと `sh run.sh r3 23` で JSON にし、手順を見てポイントとヒントを書く）。
  水のマスにも高さの数字を書く（`.` や `~` にすると、箱が沈まずに消える）。
  つまずいた所：予備の鉄球は `item(x, y, 'spare')`（'ball' は道具にない。地面に置く鉄球は `one('ball', x, y)`）。主人公は坂を歩けない（降りる段を別に作る）。
  解けない・状態が多すぎるときは、まず `godot --headless -s` で手順をなぞって（PuzzleSolver.decode と act）思った通りに動くか確かめる。

## 構成

```
scripts/puzzle/  パズルのルール（RefCounted、描画に依存しない。単体テストできる）
  stage_data.gd      ステージの JSON の読み書き（to_dict と from_dict が往復する。後でステージを作るモードに使う）。kinds は図鑑の id
  puzzle_state.gd    局面と1ターンのルール（move・drop・ladder・descend → 敵が歩く → 射手が撃つ → 判定）。layer 0 は地面、1 は浮き足場。
                     箱（crates、積める）・氷・鏡・イノシシ・門に挟まる。events は描画用（z0・z1 は高さ）。preview は敵のこれから
  puzzle_solver.gd   幅優先で最短の手数を出す（親をたどって手順も出す。need_shard でかけらを取る最短）。par_for が目標ターン数。encode・decode・replay は手順の文字
  regions.gd         地方（10面ずつ・裏ステージ・開く条件・次のステージ・番号の表示・continue_id はつづきの面）
  stuck_help.gd      詰まったときにヒントとお手本を出すか（失敗2回・やり直し4回・3分）
  view_fit.gd        陸（島の外でないマス）の広さと高さの差から、全体を見るときの大きさを決める
  key_binds.gd       キーの割り当て（動作ごとに2つ、入れかえ、InputMap へ apply、label、パッドのボタン、move_dir）
  memories.gd        瞳の記憶（地方ごとの言葉）。【提案】
  stage_edit.gd      カスタムのステージを道具で書きかえる（作る画面のルール）。custom_stages.gd は保存と一覧
  window_fit.gd      ウィンドウで遊ぶときの大きさ（画面に収まる 640×360 の整数倍）と置く所
  progress.gd        クリアの記録・図鑑で見たもの（seen）・持ち帰ったかけら（shards）・見たもの（flags）・実績（achieved）。user://progress.json。設定（効果音・全画面・キー）は user://settings.json（クラウドで共有しない）・達成した挑戦・勝ち抜きの記録・遊んだ記録。書くときは .tmp から入れかえて .bak を残す。星と star_goal（次の星の線）
  challenges.gd      挑戦：面ごとの条件の言葉・手の記録から数える（tally）・達成したか（met）・もうやぶったか（broken）
  marathon.gd        勝ち抜き：コース・失敗3回・記録
  extras.gd          試練が開く条件・鉄球の見た目・達成率と称号
  solver_job.gd      PuzzleSolver を別のスレッドで（作る画面）
  achievements.gd    実績の一覧と、記録から取れたかを決める所。steam_link.gd は Steam へ送る（GodotSteam とアプリの番号があるときだけ）
  codex.gd           図鑑の一覧（id → 分類・名前・説明）
scripts/play/    遊ぶ画面（ルールを持って描くだけの薄い層）
  board.gd           地形（Terrain）・小物・主人公・敵・鉄球を置き、動きを見せる。入力は try_action / click
  board_overlay.gd   敵の動き・射手が次に撃つ所・弾・カーソルの下のマス・主人公の頭の上の印
  hud.gd             ステージの名前・目標・ターン数・星の線・操作・ポイントとヒントの帯（画面の下）・クリアとやられたときの窓・お手本・ほめ言葉・理由の言葉
  tool_icons.gd      作る画面の道具のアイコン（模型を SubViewport で写して 28×28 に）
  menus.gd           はじめの画面・基本ルール・ステージを選ぶ（地方のタブ）・瞳の記憶・カスタムの一覧・図鑑（分類のタブ、回る模型）・設定・キーの割り当て
  editor.gd          カスタムの作る画面（道具・設定の窓・右の決める欄・注意の窓・ためす・保存）
  platform_ghost.gd  浮き足場の下の物を、板の上からふちの線で見せる（CanvasGroup とシェーダー）
  puzzle_props.gd    パズルだけの小物（旗・ワープ床・ジャンプ台・はしご・縄・記憶のかけら・坂・磁石・ひび・動く床・紙吹雪）
  main.gd            はじめの画面と遊ぶ画面の切りかえ、操作（キー・パッド）、カメラ、詰まったときの助けとお手本、画面の確認の引数
stages/          ステージのデータ（docs/design.md 6章）
scripts/audio/bgm_synth.gd・bgm.gd  BGM（パズルだけのもの）。BgmSynth が曲を作り（コード・決まった種、VERSION を上げると作り直す）、Bgm が鳴らす（2つの鳴らす所で入れかえ）
scripts/render/ scripts/audio/ scripts/game/ scripts/rules/  アクションゲームから写したもの（Terrain・HeroModel・EnemyModels・Props など）。
                 なるべく書き換えない（書き換えたら、ここに書く）。stack_sprite.gd に view_extent（全体を見るときの描く範囲）を足した。
                 stack_camera.gd に key_turn（false で Q/E の回転をしない）を足した。voxel_model.gd に atlas()（輪切りを縦に並べた1枚の絵）、
                 stack_sprite.gd はそれを draw_texture_rect_region で描く（copy_layers・layer_count）。
                 警告をなくすため、terrain.gd（使っていない変数・引数）と atmosphere.gd（len という名前）を少し直した（動きは同じ）。
                 2026-11-29：stack_sprite.gd に white_flash（flash.gdshader）と hit_shake を足した。sfx.gd の play に pitch（音の高さ）を足した。
                 2026-12-10（PC）：stack_sprite.gd の Z_PER_PX を10に・浮き足場の下の奥行き、terrain.gd に cooled（冷えた岩）の面。
                 2026-12-22：atmosphere.gd の霧・溶岩・塔の明かりを上げた（暗くて段差が見えにくかった）。
                 2026-12-24：backdrop.gd・backdrop.gdshader（パズルだけの背景。地方ごとの空・星・遠くの島・雲）。Terrain.add_background は使わない。
                 2026-12-24：voxel_grid.gd・figure.gd・hero_model.gd・hero_anim.gd・enemy_models.gd・terrain.gd（木・岩・壁）をアクションゲームの e5861a1 に合わせた。パズルだけの違い：
                 voxel_grid.gd に next_zoom（ぬしを引きのばさず細かいまま大きく組む）と recolor、hero_model.gd に grid（影の敵が使う）、enemy_models.gd に zoomed・射手の弓を少し前に、
                 terrain.gd の rock_model は低い岩、voxel_model.gd の atlas は ImageTexture のまま（切り取って詰めた場所は rects・offs）、stack_sprite.gd に body_px、
                 flash.gdshader は COLOR に絵の色をかけなおさない（当たったあと暗いままになる不具合だった）。
                 hit_spark.gd・defeat_fx.gd・flash.gdshader はアクションゲームから写した（defeat_fx は _layers の代わりに copy_layers を使う）。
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
