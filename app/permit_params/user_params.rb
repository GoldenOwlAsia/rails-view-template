class UserParams
  class << self
    def permitted_attributes
      updatable_attributes + [
        :email,
        :password,
        :password_confirmation
      ]
    end

    # Email and password are set once, on create. After that only the account's
    # owner changes them, through Devise.
    def updatable_attributes
      [
        :first_name,
        :last_name
      ]
    end
  end
end
