Rails.application.config.filter_parameters += %i[
  authorization
  current_password
  password
  password_confirmation
  secret
  token
]
