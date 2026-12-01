ActiveSupport.on_load(:active_storage_blob) do
  # Filename search does not need access to blob associations.
  def self.ransackable_associations(auth_object = nil)
    []
  end

  def self.ransackable_attributes(auth_object = nil)
    %w[filename]
  end
end
