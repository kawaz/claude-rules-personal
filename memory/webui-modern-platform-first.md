# webui はモダン CSS / JS を積極採用する (Baseline 基準)

kawaz の webui (`ccmsg-webui` 等) では最新の JS / CSS 仕様を積極採用し、古いハックで代替しない (Safari 27 以降で Baseline 入りした機能が多い)。

- **採用基準**: Baseline (`web-platform-dx` の Newly / Widely available) を根拠とし、DR / DESIGN に利用機能と Baseline 状態を明記する
- **対象例**: 相対色構文 `oklch(from ...)`、`color-mix()`、`@property`、`light-dark()`、`@container`、`:has()`、`@scope`、`@layer`、`field-sizing`、`popover`、`dialog`、View Transitions、scroll-driven animations
- **ブラウザネイティブ挙動を JS で再実装しない**: スクロール追従・貼り付き・引っかかり・伸縮・位置固定は `scroll-snap` / `overflow-anchor` / `position: sticky` / `resize` / anchor positioning 等の CSS に任せ、JS は明示操作 (「末尾へ」ボタン等) のみに限定する (自前制御は WebKit と Chromium で挙動が割れて破綻しやすい。例: iOS で `scrollIntoView` が祖先区画まで動かしタブ行が画面外へ流れた)
- **対象ブラウザ**: 最新の Chrome と Safari のみ (Firefox や旧版は保証対象外)。Baseline も「最新 Chrome / Safari で使えるか」で判断し、Widely まで待たない
