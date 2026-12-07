// rules-personal plugin が $.state に保持する状態の型定義 (validate 時に照合される)
export interface ThinkingGuardState {
  /** session.start の isInteractive。false (-p 等) の場合は何もしない */
  isInteractive: boolean
  /** 直前ターンの thinking で決めつけ語を検知済み。次の prompt.submit で reminder を付与して false に戻す */
  reminderPending: boolean
}

declare module 'claude-code' {
  interface PluginState {
    'rules-personal': {
      thinkingGuard: ThinkingGuardState
    }
  }
}
