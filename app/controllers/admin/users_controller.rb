module Admin
  class UsersController < BaseController
    include Crudable

    COLLECTION_INCLUDES = [
      :avatar_attachment,
      :roles
    ].freeze

    crud_to class: User,
      searchable: true,
      collection_variable: :@users,
      collection_includes: COLLECTION_INCLUDES

    private

    def resource_permitted_params
      attributes = action_name == 'update' ? UserParams.updatable_attributes : UserParams.permitted_attributes

      params.expect(user: attributes)
    end
  end
end
