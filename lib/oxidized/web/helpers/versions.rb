module Oxidized
  module API
    module Helpers
      # Lookup in the list of versions of a node, newest first
      module Versions
        private

        # The stored versions of a node, newest first. Raises NodeNotFound for
        # an unknown node, returns [] for a node without stored versions or an
        # output without versions (e.g. file). +group+ is the group of the URL.
        def stored_versions_of(node, group)
          with_url_group(group) { |g| api.stored_versions(node, group: g) }
        rescue Oxidized::ConfigNotFound, Oxidized::NotSupported
          []
        end

        # The diff ({ patch:, stat: }) of +oid+ compared to +oid2+ or to its
        # parent, nil if there is none. +group+ is the group of the URL.
        def stored_diff_or_nil(node, group, oid, oid2)
          with_url_group(group) { |g| api.stored_diff(node, oid, oid2, group: g) }
        rescue Oxidized::VersionNotFound, Oxidized::NotSupported
          nil
        end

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
