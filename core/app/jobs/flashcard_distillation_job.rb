class FlashcardDistillationJob < ApplicationJob
  queue_as :default

  def perform(user = nil)
    if user
      Flashcard::Distillation.new(user).distill!
    else
      Flashcard::Distillation.pending_users.find_each do |pending_user|
        self.class.perform_later(pending_user)
      end
    end
  end
end
