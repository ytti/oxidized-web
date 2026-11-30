require 'erb'
require 'charlock_holmes'

module Oxidized
  module API
    module Helpers
      # Formatting of times, diffs and text for display
      module Formatting
        STATUS_ICONS = {
          'success' => 'bi-check-circle-fill text-success',
          'no_connection' => 'bi-x-circle-fill text-danger',
          'fail' => 'bi-x-circle-fill text-danger',
          'timelimit' => 'bi-clock-fill text-warning-emphasis',
          'never' => 'bi-dash-circle text-body-secondary'
        }.freeze

        private

        # CSS classes of the icon for a node status. The status is not shown by
        # color alone, so that it stays readable with color vision deficiencies.
        def status_icon_class(status)
          STATUS_ICONS.fetch(status.to_s, 'bi-question-circle text-body-secondary')
        end

        # give the time elapsed between now and a date (Time object)
        def time_from_now(date)
          return "no time specified" if date.nil?

          raise "time_from_now needs a Time object" unless date.instance_of? Time

          t = (Time.now - date).to_i
          mm, ss = t.divmod(60)
          hh, mm = mm.divmod(60)
          dd, hh = hh.divmod(24)
          if dd.positive?
            "#{dd} days #{hh} hours ago"
          elsif hh.positive?
            "#{hh} hours #{mm} min ago"
          else
            "#{mm} min #{ss} sec ago"
          end
        end

        # Splits a diff into two side-by-side views (old and new), as on GitHub.
        # nil is inserted on one side to align a line added or removed on the other.
        # The lines are not HTML-escaped, see diff_lines_html.
        def diff_view(diff)
          old_diff = []
          new_diff = []

          convert_to_utf8(diff).each_line do |line|
            if /^\+/.match(line)
              new_diff.push(line)
            elsif /^-/.match(line)
              old_diff.push(line)
            else
              new_diff.push(line)
              old_diff.push(line)
            end
          end

          length_o = old_diff.count
          length_n = new_diff.count
          (0..[length_o, length_n].max).each do |i|
            break if i > [length_o, length_n].min

            if /^-.*/.match(old_diff[i]) && !/^\+.*/.match(new_diff[i])
              new_diff.insert(i, nil)
              length_n += 1
            elsif !/^-.*/.match(old_diff[i]) && /^\+.*/.match(new_diff[i])
              old_diff.insert(i, nil)
              length_o += 1
            end
          end
          { old_diff: old_diff, new_diff: new_diff }
        end

        # HTML for one side of a diff_view, one <div> per line. An empty line
        # (&nbsp;) aligns the lines with the other side.
        def diff_lines_html(lines)
          lines.map do |line|
            next "<div>&nbsp;\n</div>" if line.nil?

            css_class = if line.start_with?('+') then 'added'
                        elsif line.start_with?('-') then 'deleted'
                        elsif /^@@\s.*@@.*$/.match?(line) then 'diff-index'
                        end
            tag = css_class ? "<div class=\"#{css_class}\">" : '<div>'
            "#{tag}#{ERB::Util.html_escape(line)}</div>"
          end.join
        end

        # Converts text to UTF-8, returns a placeholder message for binary data
        def convert_to_utf8(text)
          text_to_utf8(text) || 'The text contains binary values - cannot display'
        end

        # Converts text to UTF-8, returns nil for binary data
        def text_to_utf8(text)
          # CharlockHolmes raises U_STRING_NOT_TERMINATED_WARNING on empty strings
          return text.dup.force_encoding('UTF-8') if text.empty?

          detection = ::CharlockHolmes::EncodingDetector.detect(text)
          return unless detection[:type] == :text

          ::CharlockHolmes::Converter.convert text, detection[:encoding], 'UTF-8'
        end
      end
    end
  end
end
