module ApplicationHelper
  def format_cny(amount)
    value = amount.to_f
    if value.zero?
      "¥0.00"
    elsif value.abs < 0.01
      format("¥%.4f", value)
    else
      number_to_currency(value, unit: "¥", precision: 2)
    end
  end
end
