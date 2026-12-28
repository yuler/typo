class FlashcardDistillationJob < ApplicationJob
  queue_as :default

  def perform(user = nil)
    if user
      Flashcard::Distillation.new(user).distill!
    else
      Flashcard::Distillation.distill_all!
    end
  end
end
