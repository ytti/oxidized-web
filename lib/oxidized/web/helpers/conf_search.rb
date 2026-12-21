require 'erb'

module Oxidized
  module API
    module Helpers
      # Config search over the configs of all nodes
      module ConfSearch
        # lines of context shown around each config search match
        CONF_SEARCH_CONTEXT_LINES = 2
        # Matches collected per config. The search of a config stops there,
        # which bounds memory and time for patterns matching very often (x*).
        CONF_SEARCH_MAX_HITS = 100
        # snippets shown per node by default, and the choices offered in the
        # search form
        CONF_SEARCH_MAX_MATCHES_DEFAULT = 1
        CONF_SEARCH_MAX_MATCHES_OPTIONS = [1, 5, 20, CONF_SEARCH_MAX_HITS].freeze

        # Raised when the whole search takes longer than the setting
        # conf_search_timeout
        class SearchTimeoutError < StandardError; end

        private

        # Search the configs of all nodes (or only the node with the full name
        # +search_node+) with +regexp+ and return the matching nodes with at
        # most +limit+ snippets each
        def conf_search_nodes(regexp, limit, search_node = nil)
          @conf_search_deadline = conf_search_clock + settings.conf_search_timeout
          api.nodes.filter_map do |n|
            next if search_node && n[:full_name] != search_node

            check_conf_search_deadline
            config = stored_config_or_nil n
            next unless config

            # binary configs cannot be searched
            config = text_to_utf8(config)
            next unless config

            matches, truncated = config_search_matches config, regexp
            next if matches.empty?

            # match_count is the number of snippets before the per-node limit,
            # truncated tells that the config has more than CONF_SEARCH_MAX_HITS matches
            { node: n[:name], full_name: n[:full_name],
              match_count: matches.length, truncated: truncated,
              matches: matches.first(limit) }
          end
        end

        # The stored configuration of the node, nil if there is none (e.g. not
        # yet backed up, not supported by the output or removed from the source
        # in the meantime)
        def stored_config_or_nil(node)
          api.stored_config(node[:name], group: node[:group])
        rescue Oxidized::NodeNotFound, Oxidized::ConfigNotFound, Oxidized::NotSupported
          nil
        end

        # Keyword arguments for Regexp.new setting the match timeout.
        # Regexp timeouts need Ruby >= 3.2
        # TODO: remove the check when Ruby < 3.2 is no longer supported
        def conf_search_regexp_timeout
          return {} unless Regexp.respond_to?(:timeout)

          { timeout: settings.conf_search_regexp_timeout }
        end

        def conf_search_clock
          Process.clock_gettime(Process::CLOCK_MONOTONIC)
        end

        def check_conf_search_deadline
          raise SearchTimeoutError if @conf_search_deadline && conf_search_clock > @conf_search_deadline
        end

        # Regexp::TimeoutError only exists in Ruby >= 3.2
        def regexp_timeout_error?(error)
          defined?(Regexp::TimeoutError) && error.is_a?(Regexp::TimeoutError)
        end

        # Number of snippets to return per node from the +search_max_matches+
        # parameter: an integer from 1 to CONF_SEARCH_MAX_HITS. Larger values are
        # reduced to CONF_SEARCH_MAX_HITS, anything else (missing, not a number,
        # < 1) gives the default.
        def conf_search_max_matches(param)
          value = Integer(param.to_s, 10, exception: false)
          return CONF_SEARCH_MAX_MATCHES_DEFAULT unless value&.positive?

          [value, CONF_SEARCH_MAX_HITS].min
        end

        # Choices for the snippets-per-node select, including a value outside
        # the predefined options that was requested directly (e.g. via the API)
        def conf_search_max_matches_options
          (CONF_SEARCH_MAX_MATCHES_OPTIONS | [@max_matches]).sort
        end

        # Give one entry per distinct region of the config matching +regexp+.
        # The regexp runs against the whole config, so patterns that span lines
        # (\n, \R, [\s\S], /m with .) and string anchors (\A, \z) work. Lines are
        # only used to build the snippet. Context windows that overlap or touch
        # are merged so nearby matches do not return duplicate snippets.
        # +line_number+ remains the first match for API compatibility;
        # +line_numbers+ contains every line a match touches in the region.
        # Each snippet line has +highlights+: [from, to) character ranges of the
        # match on that line.
        # Only the first CONF_SEARCH_MAX_HITS matches are used. Returns the entries
        # and whether the config has more matches.
        def config_search_matches(config, regexp)
          # most configs do not match; skip building the line index for them
          return [[], false] unless regexp.match?(config)

          lines = config.lines
          return [[], false] if lines.empty?

          line_starts = lines.each_with_object([0]) { |line, starts| starts << (starts.last + line.length) }
          lines = lines.map(&:chomp)
          hits, truncated = config_search_hits(config, regexp, line_starts)

          highlights = config_search_highlights(hits, lines, line_starts)
          matches = config_search_regions(hits, lines.length).map do |region|
            snippet = (region[:from]..region[:to]).map do |index|
              { number: index + 1, text: lines[index], match: highlights.has_key?(index),
                highlights: highlights.fetch(index, []) }
            end
            line_numbers = snippet.filter_map { |line| line[:number] if line[:match] }
            { line_number: line_numbers.first, line_numbers: line_numbers, snippet: snippet }
          end
          [matches, truncated]
        end

        # The first CONF_SEARCH_MAX_HITS matches of +regexp+ in +config+, with
        # their character offsets and the first and last line they touch, and
        # whether there are more matches
        def config_search_hits(config, regexp, line_starts)
          hits = []
          config.scan(regexp) do
            check_conf_search_deadline
            from, to = Regexp.last_match.offset(0)
            first = config_search_line_at(line_starts, from)
            # a zero-width match sits on one line; otherwise the line of the
            # last matched character, so a match ending in "\n" stays on its line
            last = to > from ? config_search_line_at(line_starts, to - 1) : first
            hits << { from: from, to: to, first: first, last: last }
            # one more than needed, to know whether there are more matches
            break if hits.length > CONF_SEARCH_MAX_HITS
          end
          [hits.first(CONF_SEARCH_MAX_HITS), hits.length > CONF_SEARCH_MAX_HITS]
        end

        # Index of the line that holds character +offset+
        def config_search_line_at(line_starts, offset)
          (line_starts.bsearch_index { |start| start > offset } || (line_starts.length - 1)) - 1
        end

        # Map of line index => [from, to) ranges of matched text on that line.
        # A line is a key if any match touches it, even when only its newline
        # or a zero-width position matched.
        def config_search_highlights(hits, lines, line_starts)
          hits.each_with_object({}) do |hit, highlights|
            (hit[:first]..hit[:last]).each do |index|
              ranges = (highlights[index] ||= [])
              from = [hit[:from] - line_starts[index], 0].max
              to = [hit[:to] - line_starts[index], lines[index].length].min
              ranges << [from, to] if to > from
            end
          end
        end

        # Line ranges to show: each match plus context, merged when they
        # overlap or touch
        def config_search_regions(hits, line_count)
          hits.each_with_object([]) do |hit, merged|
            from = [hit[:first] - CONF_SEARCH_CONTEXT_LINES, 0].max
            to = [hit[:last] + CONF_SEARCH_CONTEXT_LINES, line_count - 1].min

            if merged.any? && from <= merged.last[:to] + 1
              merged.last[:to] = [merged.last[:to], to].max
            else
              merged << { from: from, to: to }
            end
          end
        end

        # HTML-escape +text+, wrapping each [from, to) range in <mark>
        def highlight_ranges(text, ranges)
          html = +''
          pos = 0
          ranges.each do |from, to|
            html << ERB::Util.html_escape(text[pos...from])
            html << "<mark>#{ERB::Util.html_escape(text[from...to])}</mark>"
            pos = to
          end
          html << ERB::Util.html_escape(text[pos..])
        end

        # HTML for one config search snippet: line-numbered text with the
        # matches highlighted
        def snippet_html(match)
          width = match[:snippet].last[:number].to_s.length
          match[:snippet].map do |line|
            "#{line[:number].to_s.rjust(width)}: #{highlight_ranges(line[:text], line[:highlights])}"
          end.join("\n")
        end
      end
    end
  end
end
