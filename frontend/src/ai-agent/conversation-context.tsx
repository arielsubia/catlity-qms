import { createContext, useContext, useState, type ReactNode } from 'react'

import type { Dispatch, SetStateAction } from 'react'

export interface UserMessage {
  id: string
  kind: 'user'
  text: string
}

export interface AssistantMessage {
  id: string
  kind: 'assistant'
  text: string
  references: { document: string; section: string }[]
}

export interface TypingMessage {
  id: string
  kind: 'typing'
}

export type ChatMessage = UserMessage | AssistantMessage | TypingMessage

export const NormativeConversationContext = createContext<
  [ChatMessage[], Dispatch<SetStateAction<ChatMessage[]>>] | null
>(null)

export const useNormativeConversation = () => {
  const conversation = useContext(NormativeConversationContext)
  if (!conversation) {
    throw new Error('Normative conversation must be used within its provider.')
  }
  return conversation
}

export const NormativeConversationProvider = ({ children }: { children: ReactNode }) => {
  const conversation = useState<ChatMessage[]>([])
  return (
    <NormativeConversationContext.Provider value={conversation}>
      {children}
    </NormativeConversationContext.Provider>
  )
}
