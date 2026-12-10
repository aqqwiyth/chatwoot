class Api::V1::Accounts::WecomContactLinksController < Api::V1::Accounts::BaseController
  SCENE_FORMAT = /\A[A-Za-z0-9_-]{0,32}\z/
  SCENE_PARAM_MAX_BYTES = 128

  before_action :fetch_inbox
  rescue_from WecomCustomerService::ApiError, with: :render_wecom_error

  def create
    inputs = params.permit(:scene, :scene_param)
    scene = inputs[:scene].to_s
    scene_param = inputs[:scene_param].to_s

    return render_invalid(:scene) unless valid_string?(:scene, inputs) && SCENE_FORMAT.match?(scene)
    return render_invalid(:scene_param) unless valid_string?(:scene_param, inputs) && scene_param.bytesize <= SCENE_PARAM_MAX_BYTES
    return render_invalid(:scene_required) if scene.empty? && !scene_param.empty?

    client = WecomCustomerService::ApiClient.new(channel: @inbox.channel)
    render json: { url: client.contact_link(scene: scene, scene_param: scene_param) }
  end

  private

  def fetch_inbox
    @inbox = Current.account.inboxes.find(params[:id])
    authorize @inbox, :update?
    head :not_found unless @inbox.wecom_customer_service?
  end

  def valid_string?(key, inputs)
    params[key].nil? || inputs[key].is_a?(String)
  end

  def render_invalid(key)
    render json: { message: I18n.t("errors.wecom_contact_link.#{key}") }, status: :unprocessable_entity
  end

  def render_wecom_error(error)
    render json: { message: error.message }, status: :unprocessable_entity
  end
end
