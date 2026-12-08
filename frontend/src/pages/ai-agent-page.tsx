import { Alert, Button, Input, List, Popover, Typography } from 'antd'
import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import { useEffect, useRef, useState } from 'react'

import type { ChatMessage } from '../ai-agent/conversation-context'
import { useNormativeConversation } from '../ai-agent/use-normative-conversation'
import { ApiError } from '../api/http'
import { queryNormative, type NormativeReference } from '../api/normative-api'

const MAX_QUESTION_LENGTH = 1000

const nextId = () => crypto.randomUUID()

// The notes are plain text in a private bucket: document and section are the file name.
const ReferenceLink = ({ reference }: { reference: NormativeReference }) => (
  <li>
    <Popover
      trigger="click"
      title="Study note"
      content={
        <div>
          <p>Document: {reference.document}</p>
          <p>Section: {reference.section}</p>
          <p>This note is stored in the private knowledge base bucket and has no public page.</p>
        </div>
      }
    >
      <Typography.Link
        href={`#${encodeURIComponent(reference.document)}`}
        onClick={(event) => {
          event.preventDefault()
        }}
      >
        {reference.document}
      </Typography.Link>
    </Popover>
  </li>
)

const MessageBody = ({ message }: { message: ChatMessage }) => {
  if (message.kind === 'typing') {
    return (
      <>
        <span className="ai-agent-role">Normative Advisor</span>
        <span role="status">Typing...</span>
      </>
    )
  }

  if (message.kind === 'user') {
    return (
      <>
        <span className="ai-agent-role">You</span>
        <Typography.Paragraph className="ai-agent-answer">{message.text}</Typography.Paragraph>
      </>
    )
  }

  return (
    <>
      <span className="ai-agent-role">Normative Advisor</span>
      <div className="ai-agent-answer">
        <ReactMarkdown remarkPlugins={[remarkGfm]}>{message.text}</ReactMarkdown>
      </div>
      {message.references.length > 0 && (
        <div className="ai-agent-notes">
          <Typography.Text strong>Study notes</Typography.Text>
          <ul className="ai-agent-references">
            {message.references.map((reference, index) => (
              <ReferenceLink key={`${message.id}-${index}`} reference={reference} />
            ))}
          </ul>
        </div>
      )}
    </>
  )
}

export const AiAgentPage = () => {
  const [messages, setMessages] = useNormativeConversation()
  const [draft, setDraft] = useState('')
  const [pending, setPending] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const alive = useRef(true)

  useEffect(() => {
    alive.current = true
    return () => {
      alive.current = false
    }
  }, [])

  const send = async () => {
    const question = draft.trim()
    if (question.length === 0 || pending) {
      return
    }

    const typingId = nextId()
    setDraft('')
    setError(null)
    setPending(true)
    setMessages((current) => [
      ...current,
      { id: nextId(), kind: 'user', text: question },
      { id: typingId, kind: 'typing' },
    ])

    try {
      const result = await queryNormative(question)
      setMessages((current) =>
        current.map((item) =>
          item.id === typingId
            ? {
                id: typingId,
                kind: 'assistant',
                text: result.answer,
                references: result.references,
              }
            : item,
        ),
      )
    } catch (err: unknown) {
      setMessages((current) => current.filter((item) => item.id !== typingId))
      if (alive.current) {
        setError(err instanceof ApiError ? err.message : 'Could not ask the normative advisor.')
      }
    } finally {
      if (alive.current) {
        setPending(false)
      }
    }
  }

  return (
    <div className="ai-agent-page">
      <Typography.Title level={2}>AI Agent ✨</Typography.Title>
      {error && <Alert type="error" showIcon className="auth-alert" title={error} />}
      <List
        className="ai-agent-messages"
        dataSource={messages}
        rowKey="id"
        locale={{ emptyText: 'Ask a question about the study notes.' }}
        renderItem={(message) => (
          <List.Item>
            <div className="ai-agent-message">
              <MessageBody message={message} />
            </div>
          </List.Item>
        )}
      />
      <div className="ai-agent-composer">
        <Input.TextArea
          rows={3}
          maxLength={MAX_QUESTION_LENGTH}
          showCount
          value={draft}
          placeholder="Ask about the study notes"
          aria-label="Question"
          disabled={pending}
          onChange={(event) => setDraft(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === 'Enter' && !event.shiftKey && !event.nativeEvent.isComposing) {
              event.preventDefault()
              void send()
            }
          }}
        />
        <Button
          type="primary"
          onClick={() => {
            void send()
          }}
          disabled={pending || draft.trim().length === 0}
        >
          Send
        </Button>
      </div>
    </div>
  )
}
