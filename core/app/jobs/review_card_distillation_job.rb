class ReviewCardDistillationJob < ApplicationJob
  queue_as :default

  def perform(account = nil, batch_size: ReviewCard::Distillation::DEFAULT_BATCH_SIZE)
    if account
      ReviewCard::Distillation.distill_account!(account, batch_size: batch_size)
    else
      ReviewCard::Distillation.distill_all_accounts!(batch_size: batch_size)
    end
  end
end
