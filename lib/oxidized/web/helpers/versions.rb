module Oxidized
  module API
    module Helpers
      # Lookup in the list of versions of a node, newest first
      module Versions
        private

        # The version +oid+ is compared with in a diff: +oid2+ if given, else
        # the version before +oid+. Returns { oid:, num:, time: } or nil if
        # there is no such version.
        def diff_base_version(versions, oid, oid2)
          index = if oid2
                    versions.index { |v| v[:oid].to_s == oid2 }
                  else
                    i = versions.index { |v| v[:oid].to_s == oid }
                    i + 1 if i
                  end
          return if index.nil? || index >= versions.count

          { oid: versions[index][:oid], num: versions.count - index, time: versions[index][:time] }
        end
      end
    end
  end
end
