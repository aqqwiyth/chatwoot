class WecomCustomerService::ConversationResolver
  def initialize(contact_inbox:, ended_event:, event_time:, entry:, scene:)
    @contact_inbox = contact_inbox
    @inbox = contact_inbox.inbox
    @ended_event = ended_event
    @event_time = event_time
    @entry = entry
    @scene = scene
  end

  def perform
    conversation = previous_conversation
    return restart_conversation(conversation) if @entry == :restarted

    if conversation && reusable?(conversation)
      conversation.with_lock { conversation.update!(extensions: conversation.extensions.merge(scene_extensions)) } if @scene.present?
      return conversation
    end
    return if @entry == :historical

    create_conversation
  end

  private

  def restart_conversation(conversation)
    conversation.resolved! if conversation && !conversation.resolved?
    create_conversation
  end

  def create_conversation
    @contact_inbox.conversations.create!(
      account_id: @inbox.account_id,
      inbox: @inbox,
      contact_id: @contact_inbox.contact_id,
      extensions: scene_extensions
    )
  end

  def scene_extensions
    @scene.present? ? { 'wecom_scene' => @scene } : {}
  end

  def previous_conversation
    conversations = @contact_inbox.conversations.order(created_at: :desc, id: :desc)
    return historical_conversation(conversations) if @ended_event || @entry == :historical

    conversations = conversations.where.not(status: :resolved) unless @inbox.lock_to_single_conversation
    conversations.first
  end

  def historical_conversation(conversations)
    conversation_id = Message.where(conversation_id: conversations.unscope(:order).select(:id), created_at: ..@event_time)
                             .where("extensions ->> 'provider' = 'wecom_customer_service'")
                             .reorder(created_at: :desc, id: :desc).pick(:conversation_id)
    return conversations.find_by(id: conversation_id) if conversation_id

    conversations.where('created_at < ?', @event_time + 1.second).first
  end

  def reusable?(conversation)
    @ended_event || @entry == :historical || !(conversation.resolved? && conversation.extensions['wecom_session_ended'] == true)
  end
end
