class UserParams
  class << self
    def permitted_attributes
      updatable_attributes + [
        :email,
        :password,
        :password_confirmation
      ]
    end

    def updatable_attributes
      [
        :first_name,
        :last_name
      ]
    end
  end
end
