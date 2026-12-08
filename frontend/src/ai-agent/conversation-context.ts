import { createContext, type Dispatch, type SetStateAction } from 'react'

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
