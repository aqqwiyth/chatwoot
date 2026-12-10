class WecomCustomerService::EntryWindow
  DURATION = 48.hours

  def initialize(session)
    @session = session
  end

  # The caller holds the platform session lock while saving the conversation and its first message.
  def open(at, contact_inbox:)
    restore_history(contact_inbox, at) unless last_boundary
    boundary = last_boundary
    return :historical if boundary && at < boundary
    return :current if current?(at)

    @session.update!(entry_started_at: at, entry_ended_at: nil)
    boundary ? :restarted : :started
  end

  def close(at)
    return if @session.entry_started_at && at < @session.entry_started_at
    return if @session.entry_ended_at && at <= @session.entry_ended_at

    @session.update!(entry_ended_at: at)
  end

  private

  def last_boundary
    @session.entry_ended_at || @session.entry_started_at
  end

  def current?(at)
    started_at = @session.entry_started_at
    @session.entry_ended_at.nil? && started_at && at < started_at + DURATION
  end

  def restore_history(contact_inbox, at)
    history = Message.where(conversation_id: contact_inbox.conversations.select(:id), created_at: ..at)
                     .where("extensions ->> 'provider' = 'wecom_customer_service'")
    entries, ended_at = entries_since_last_end(history, at)
    started_at = nil
    entries.pluck(:created_at).each do |entry_at|
      started_at = entry_at if started_at.nil? || entry_at >= started_at + DURATION
    end
    @session.update!(entry_started_at: started_at, entry_ended_at: started_at ? nil : ended_at)
  end

  def entries_since_last_end(history, at)
    endings = history.where("extensions #>> '{wecom,event_type}' = 'session_status_change'")
                     .where("extensions #>> '{wecom,raw_message,event,change_type}' = '3'")
    manual_end, manual_end_id = endings.reorder(created_at: :desc, id: :desc).pick(:created_at, :id)
    auto_end = @session.observed_at if @session.source == 'auto_close' && @session.observed_at <= at
    entries = history.where("message_type = :incoming OR extensions #>> '{wecom,event_type}' = 'enter_session'",
                            incoming: Message.message_types.fetch(:incoming))
    return [entries.where('created_at >= ?', auto_end), auto_end] if auto_end && (manual_end.nil? || auto_end >= manual_end)
    return [entries.where('(created_at, id) > (?, ?)', manual_end, manual_end_id), manual_end] if manual_end

    [entries, nil]
  end
end
