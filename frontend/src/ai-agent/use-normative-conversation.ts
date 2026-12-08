import { useContext } from 'react'

import { NormativeConversationContext } from './conversation-context'

export const useNormativeConversation = () => {
  const conversation = useContext(NormativeConversationContext)
  if (!conversation) {
    throw new Error('Normative conversation must be used within its provider.')
  }
  return conversation
}
