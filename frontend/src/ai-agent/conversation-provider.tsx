import { useState, type ReactNode } from 'react'

import { NormativeConversationContext, type ChatMessage } from './conversation-context'

export const NormativeConversationProvider = ({ children }: { children: ReactNode }) => {
  const conversation = useState<ChatMessage[]>([])
  return (
    <NormativeConversationContext.Provider value={conversation}>
      {children}
    </NormativeConversationContext.Provider>
  )
}
