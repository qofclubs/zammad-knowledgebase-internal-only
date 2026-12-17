# QOC-KbLogin: the knowledge base is readable by logged-in users only.
#
# Covers every route Zammad 7.3.1 serves KB content on without a session:
#   - /help/**                           -> redirect to the login page
#   - POST /api/v1/knowledge_bases/search -> 401
#   - KB attachments (/api/v1/attachments/:id) and anything else asking
#     AnswerPolicy/CategoryPolicy        -> denied without a user
# GraphQL KB queries and the REST answer/category/feed endpoints already require
# authentication in 7.3.1. Re-check this list after every Zammad upgrade.
Rails.application.reloader.to_prepare do
  KnowledgeBase::AnswerPolicy.prepend(Module.new do
    def show?
      user.present? && super
    end

    def show_public?
      user.present? && super
    end
  end)

  KnowledgeBase::CategoryPolicy.prepend(Module.new do
    def show_public?
      user.present? && super
    end
  end)

  # Added per concrete controller, not on the base class: a subclass loaded before this
  #   runs would not inherit a callback added to its parent afterwards.
  [
    KnowledgeBase::Public::CategoriesController,
    KnowledgeBase::Public::AnswersController,
    KnowledgeBase::Public::TagsController,
    KnowledgeBase::Public::FeedsController,
  ].each do |controller|
    # Runs after the base class's preview-token check, so editor previews keep working.
    controller.before_action do
      redirect_to '/#login' if !current_user&.active?
    end
  end

  KnowledgeBase::SearchController.before_action do
    raise Exceptions::NotAuthorized, 'Authentication required' if !current_user&.active? # rubocop:disable Zammad/DetectTranslatableString
  end
end
