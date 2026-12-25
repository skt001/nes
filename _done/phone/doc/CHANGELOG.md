# 変更履歴

経緯はここにのみ記録する。READMEとソース中のコメントには現状のみを書く
(doc/CONVENTIONS.md参照)。

## asciiプロジェクトからの取り込み（2026-12-19）

- 譜面の再生を記述子方式にした。タイトル・テンポ・譜面(とSFX優先度)を
  1組で渡し、呼び出し側のテンポ書き忘れをなくした。
- math(純関数)と vram_queue(VRAM転送キュー)を追加した。
  コピーして使う前提で、不要ならファイルごと消す。
- doc/CONVENTIONS.md(開発規約)と debug/ の道具一式を追加した。
- READMEの乱数まわりの記述を実装に合わせた。

## 2026-12-19 (2)

- ノイズ効果音エンジン `noise_sfx.s` を導入。種別番号がそのまま優先度で、未知の種別では状態を変えない。初期化は sound_init、更新はNMI。サンプルのAボタンで小爆発音も鳴らす。
- キュー転送の無駄を削減（PPUSTATUS読み出しは最初の一回、添字はXで回す）。

## 2026-12-24

- DTMF信号を鳴らすエンジン `dtmf.s` を追加した。ノイズ効果音と同じく
  Pulse譜面エンジンとは独立した別経路で、低群をPulse1、高群をPulse2で鳴らす。
  キーと周波数の対応は別表 `dtmf_table.s`(`tools/gen_dtmf_table.py` で生成、
  `debug/verify_dtmf_table.py` で検算)、譜面の仕様は `doc/DTMF_SPEC.txt`。
- `sound.s` に `sound_play_dtmf` / `sound_stop_dtmf` を追加した。`sound_update` が
  DTMFを先に更新し、動作中はBGM 1ch・BGM 2ch・SFXの発音を、既存の抑止の
  仕組みで止める。既存の3つのエンジン(`snd_1ch.s`・`snd_2ch.s`・`sfx.s`)は
  変更していない。抑止の解除後にタイ中の音を書き直す処理は、エンジンを
  純粋に保つため入れていない。
- タイトル画面のAボタンで、サンプル(全16キー)を鳴らす。

