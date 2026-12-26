json.refined_text @refined_text
json.completion_id @completion_id
json.cards @cards, partial: "api/v1/review_cards/review_card", as: :review_card
