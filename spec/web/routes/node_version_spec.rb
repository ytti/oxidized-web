require_relative '../../spec_helper'

describe Oxidized::API::WebApp do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  before do
    @api = mock('Oxidized::Extensions::API').responds_like(Oxidized::Extensions::API)
    app.set(:api, @api)
  end

  describe 'get /node/version.?:format?' do
    # a link with the given href and title, independent of the attribute order
    def link(href, title)
      /<a(?=[^>]*\bhref="#{Regexp.escape(href)}")(?=[^>]*\btitle="#{Regexp.escape(title)}")[^>]*>/
    end

    before do
      @versions = [
        { oid: "C006", time: Time.parse("2025-02-05 19:49:00 +0100") },
        { oid: "C003", time: Time.parse("2025-02-05 19:03:00 +0100") },
        { oid: "C001", time: Time.parse("2025-02-05 19:01:00 +0100") }
      ]
    end

    it 'fetches all versions of a node without a group' do
      @api.expects(:stored_versions).with('sw5', group: nil).returns(@versions)

      get '/node/version?node_full=sw5'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_match(
        %r{<tr>\s*<td>3</td>\s*<td class="time" epoch="1738781340">2025-02-05 19:49:00 \+0100</td>}
      )

      _(last_response.body).must_match link(
        '/node/version/view?node=sw5&amp;group=&amp;oid=C006&amp;epoch=1738781340&amp;num=3',
        'configuration'
      )
      _(last_response.body).must_match link(
        '/node/version/diffs?node=sw5&amp;group=&amp;oid=C006&amp;epoch=1738781340&amp;num=3',
        'Compare with previous version'
      )
      _(last_response.body).must_match link(
        '/node/version/view?node=sw5&amp;group=&amp;oid=C001&amp;epoch=1738778460&amp;num=1',
        'configuration'
      )
      # Compare to the version previous 1 is not possible, so don't display it
      _(last_response.body).wont_match link(
        '/node/version/diffs?node=sw5&amp;group=&amp;oid=C001&amp;epoch=1738778460&amp;num=1',
        'Compare with previous version'
      )
    end

    it 'fetches all versions of a node with a group' do
      @api.expects(:stored_versions).with('sw5', group: 'group1').returns(@versions)

      get '/node/version?node_full=group1/sw5'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_match(
        %r{<tr>\s*<td>3</td>\s*<td class="time" epoch="1738781340">2025-02-05 19:49:00 \+0100</td>}
      )
    end

    it 'fetches all versions of a node with a group with /' do
      @api.expects(:stored_versions).with('sw5', group: 'gr/oup1').returns(@versions)

      get '/node/version?node_full=gr/oup1/sw5'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_match(
        %r{<tr>\s*<td>3</td>\s*<td class="time" epoch="1738781340">2025-02-05 19:49:00 \+0100</td>}
      )
    end

    it 'returns 200 when node_full is absent (no NoMethodError)' do
      @api.expects(:stored_versions).with('', group: nil).returns([])

      get '/node/version'
      _(last_response.ok?).must_equal true
    end

    it 'returns 404 with an error message when the node is not found' do
      @api.expects(:stored_versions).with('sw12', group: 'mygroup')
          .raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/version?node_full=mygroup/sw12'
      _(last_response.status).must_equal 404
      _(last_response.body).must_include '<div class="alert alert-warning">Node not found: sw12</div>'
    end

    it 'returns 404 with a JSON error message when the node is not found' do
      @api.expects(:stored_versions).with('sw12', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:stored_versions).with('sw12', group: :any).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/version.json?node_full=sw12'
      _(last_response.status).must_equal 404
      _(last_response.content_type).must_match %r{^application/json}
      _(last_response.body).must_equal '["Node not found: sw12"]'
    end

    it 'renders the html view for the format text' do
      @api.expects(:stored_versions).with('sw5', group: nil).returns(@versions)

      get '/node/version.text?node_full=sw5'
      _(last_response.ok?).must_equal true
      _(last_response.content_type).must_include 'text/html'
      _(last_response.body).must_include 'id="versionsTable"'
    end

    it 'shows an empty table for a node without stored configuration' do
      @api.expects(:stored_versions).with('sw5', group: nil).raises(Oxidized::ConfigNotFound, 'no configuration')

      get '/node/version?node_full=sw5'
      _(last_response.status).must_equal 200
      _(last_response.body).must_match %r{<tbody>\s*</tbody>}
    end

    it 'returns an empty JSON list for a node without stored configuration' do
      @api.expects(:stored_versions).with('sw5', group: nil).raises(Oxidized::ConfigNotFound, 'no configuration')

      get '/node/version.json?node_full=sw5'
      _(last_response.status).must_equal 200
      _(last_response.body).must_equal '[]'
    end

    it 'returns an empty JSON list when the output does not support versions' do
      @api.expects(:stored_versions).with('sw5', group: nil)
          .raises(Oxidized::NotSupported, 'output Oxidized::Output::File does not support version')

      get '/node/version.json?node_full=sw5'
      _(last_response.status).must_equal 200
      _(last_response.body).must_equal '[]'
    end

    it 'returns 400 when the node exists in several groups and no group is given' do
      @api.expects(:stored_versions).with('sw5', group: nil).raises(Oxidized::NodeNotFound, 'no node without group')
      @api.expects(:stored_versions).with('sw5', group: :any).raises(Oxidized::AmbiguousNode, 'specify the group')

      get '/node/version.json?node_full=sw5'
      _(last_response.status).must_equal 400
      _(last_response.body).must_equal '["specify the group"]'
    end
  end

  describe 'get /node/version/view.?:format?' do
    it 'fetches a previous version from git' do
      @api.expects(:stored_config_version).with('sw5', 'c8aa93cab5', group: nil).returns('Old configuration of sw5')

      get '/node/version/view?node=sw5&group=&oid=c8aa93cab5&epoch=1738781340&num=2'
      _(last_response.ok?).must_equal true
      _(last_response.body.include?('Old configuration of sw5')).must_equal true
      # The test needs to pass in any timezone, so we use Time.parse to get the
      # right string
      _(last_response.body).must_match(
        %r{Date of version:\s*<span class="time" epoch="1738781340">#{Regexp.escape(Time.at(1738781340).to_s)}</span>}
      )
    end

    it 'shows the configuration verbatim in a pre block' do
      configuration = "hostname sw5\n  description a & b &amp; <c>\n"
      @api.expects(:stored_config_version).with('sw5', 'c8aa93cab5', group: 'my/group').returns(configuration)

      get '/node/version/view?node=sw5&group=my/group&oid=c8aa93cab5&epoch=1738781340&num=2'
      _(last_response.ok?).must_equal true
      body = last_response.body
      _(body).must_match(
        %r{<pre[^>]*>hostname sw5\n  description a &amp; b &amp;amp; &lt;c&gt;\n</pre>}
      )
      _(body).must_include '<a href="/node/version?node_full=my/group/sw5">versions</a>'
      _(body).must_include '<b>sw5</b>'
      _(body).must_include(
        'href="/node/version/view?node=sw5&amp;group=my/group&amp;oid=c8aa93cab5&amp;' \
        'epoch=1738781340&amp;num=2&amp;format=text"'
      )
    end

    it 'does not display binary content' do
      @api.expects(:stored_config_version).with('sw5', 'c8aa93cab5', group: nil).returns("\xff\x42 binary content\x00")

      get '/node/version/view?node=sw5&group=&oid=c8aa93cab5&epoch=1738781340&num=2'
      _(last_response.ok?).must_equal true
      _(last_response.body.include?('cannot display')).must_equal true
    end

    it 'fetches a git-version when using a group containing /' do
      @api.expects(:stored_config_version).with('sw5', 'c8aa93cab5', group: 'my/group').returns('Old configuration of sw5')

      get '/node/version/view?node=sw5&group=my/group&oid=c8aa93cab5&epoch=1738781340&num=2'
      _(last_response.ok?).must_equal true
      _(last_response.body.include?('Old configuration of sw5')).must_equal true
    end

    it 'does not encode html-chars in text-format' do
      configuration = "text &/<> \n ascii;"
      @api.expects(:stored_config_version).with('sw5', 'c8aa93cab5', group: nil).returns(configuration)
      get '/node/version/view?node=sw5&group=&oid=c8aa93cab5&epoch=1738781340&num=2&format=text'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal configuration
    end

    it 'does not encode html-chars in json-format' do
      configuration = "text &/<> \n ascii;"
      @api.expects(:stored_config_version).with('sw5', 'c8aa93cab5', group: nil).returns(configuration)
      get '/node/version/view?node=sw5&group=&oid=c8aa93cab5&epoch=1738781340&num=2&format=json'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal '["text &/<> \n"," ascii;"]'
    end

    it 'converts a non-UTF-8 configuration to UTF-8 in json-format' do
      configuration = "hostname r\xE9seau\ndescription Liaison vers le b\xE2timent principal \xE0 l'\xE9tage\n".b
      @api.expects(:stored_config_version).with('sw5', 'c8aa93cab5', group: nil).returns(configuration)
      get '/node/version/view?node=sw5&group=&oid=c8aa93cab5&epoch=1738781340&num=2&format=json'

      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal(
        ["hostname réseau\n", "description Liaison vers le bâtiment principal à l'étage\n"]
      )
    end

    it 'returns 400 when oid is missing' do
      @api.expects(:stored_config_version).never

      get '/node/version/view?node=sw5&group='
      _(last_response.status).must_equal 400
      _(last_response.body).must_include '<div class="alert alert-warning">Missing parameter oid</div>'

      get '/node/version/view.json?node=sw5&oid='
      _(last_response.status).must_equal 400
      _(last_response.body).must_equal '["Missing parameter oid"]'
    end

    it 'returns 200 when group param is absent (no NoMethodError)' do
      @api.expects(:stored_config_version).with('sw5', 'c8aa93cab5', group: nil).returns('Old configuration of sw5')

      get '/node/version/view?node=sw5&oid=c8aa93cab5&epoch=1738781340&num=2'
      _(last_response.ok?).must_equal true
      _(last_response.body.include?('Old configuration of sw5')).must_equal true
    end

    it 'returns 404 with an error message when the node is not found' do
      @api.expects(:stored_config_version).with('sw12', 'c8aa93cab5', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:stored_config_version).with('sw12', 'c8aa93cab5', group: :any).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/version/view?node=sw12&oid=c8aa93cab5&epoch=1738781340&num=2'
      _(last_response.status).must_equal 404
      _(last_response.body).must_include '<div class="alert alert-warning">Node not found: sw12</div>'
    end

    it 'returns 404 when the version is not found' do
      @api.expects(:stored_config_version).with('sw5', 'C006', group: nil).raises(Oxidized::VersionNotFound)

      get '/node/version/view?node=sw5&oid=C006'
      _(last_response.status).must_equal 404
      _(last_response.body).must_include '<div class="alert alert-warning">Version not found: C006</div>'
    end

    it 'returns 404 in JSON when the version is not found' do
      @api.expects(:stored_config_version).with('sw5', 'C006', group: nil).raises(Oxidized::VersionNotFound)

      get '/node/version/view.json?node=sw5&oid=C006'
      _(last_response.status).must_equal 404
      _(last_response.body).must_equal '["Version not found: C006"]'
    end
  end

  describe 'get /node/version/diffs' do
    it 'diffs a version with the latest configuration' do
      @versions = [
        { oid: "C006", time: Time.parse("2025-02-05 19:49:00 +0100") },
        { oid: "C003", time: Time.parse("2025-02-05 19:03:00 +0100") },
        { oid: "C001", time: Time.parse("2025-02-05 19:01:00 +0100") }
      ]
      @diff = { patch: "diff --git a/sw5 b/sw5\n" \
                       "index C006..C003 100644\n" \
                       "--- a/sw5\n" \
                       "+++ b/sw5\n" \
                       "@@ -38,12 +38,12 @@ some_line\n " \
                       "unchanged line\n" \
                       "-changed line old\n" \
                       "+changed line new1\n" \
                       "+changed line new2\n " \
                       "\n " \
                       "unchanged line\n",
                stat: [1, 2] }

      @api.expects(:stored_versions).with('sw5', group: nil).returns(@versions)
      @api.expects(:stored_diff).returns(@diff)

      get '/node/version/diffs?node=sw5&group=&oid=C006&epoch=1738781340&num=3'
      _(last_response.ok?).must_equal true
      # The test needs to pass in any timezone, so we use Time.parse to get the
      # right string
      _(last_response.body).must_match(
        %r{Date of version:\s*<span class="time" epoch="1738781340">#{Regexp.escape(Time.at(1738781340).to_s)}</span>}
      )
    end

    it 'renders the old and the new version side by side' do
      versions = [
        { oid: "C006", time: Time.parse("2025-02-05 19:49:00 +0100") },
        { oid: "C003", time: Time.parse("2025-02-05 19:03:00 +0100") }
      ]
      diff = { patch: "@@ -1,2 +1,2 @@\n a & b\n-old <x>\n+new &amp;\n+added\n", stat: [2, 1] }
      @api.expects(:stored_versions).with('sw5', group: 'my/group').returns(versions)
      @api.expects(:stored_diff).with('sw5', 'C006', nil, group: 'my/group').returns(diff)

      get '/node/version/diffs?node=sw5&group=my/group&oid=C006&epoch=1738781340&num=2'
      _(last_response.ok?).must_equal true
      body = last_response.body
      # .diffs_old and .diffs_new use "white-space: pre", so the whitespace
      # between the lines is visible and must not change. The &nbsp; inserted
      # to align both sides must not be escaped.
      _(body).must_include(
        '<div class="diffs_old">' \
        "<div class=\"diff-index\">@@ -1,2 +1,2 @@\n</div>" \
        "<div> a &amp; b\n</div>" \
        "<div class=\"deleted\">-old &lt;x&gt;\n</div>" \
        "<div>&nbsp;\n</div>" \
        '</div>'
      )
      _(body).must_include(
        '<div class="diffs_new">' \
        "<div class=\"diff-index\">@@ -1,2 +1,2 @@\n</div>" \
        "<div> a &amp; b\n</div>" \
        "<div class=\"added\">+new &amp;amp;\n</div>" \
        "<div class=\"added\">+added\n</div>" \
        '</div>'
      )
      _(body).must_include 'Diff version 2 - 1 for node'
      _(body).must_include '<span class="added">added 2</span>'
      _(body).must_include '<span class="deleted">removed 1</span>'
      _(body).must_include '<a href="/node/version?node_full=my/group/sw5">versions</a>'
      _(body).must_include(
        'action="/node/version/diffs?node=sw5&amp;group=my/group&amp;oid=C006&amp;epoch=1738781340&amp;num=2"'
      )
      _(body).must_match(%r{<option value="C006">Version 2 \(.* ago\)</option>\s*<option value="C003" selected>Version 1 \(})
    end

    it 'returns 200 when group param is absent (no NoMethodError)' do
      @versions = [
        { oid: "C006", time: Time.parse("2025-02-05 19:49:00 +0100") },
        { oid: "C003", time: Time.parse("2025-02-05 19:03:00 +0100") }
      ]
      @diff = { patch: "diff --git a/sw5 b/sw5\nsome diff\n", stat: [1, 1] }

      @api.expects(:stored_versions).with('sw5', group: nil).returns(@versions)
      @api.expects(:stored_diff).with('sw5', 'C006', nil, group: nil).returns(@diff)

      get '/node/version/diffs?node=sw5&oid=C006&epoch=1738781340&num=2'
      _(last_response.ok?).must_equal true
    end

    it 'preselects oid2 and shows "No diff available" for an empty patch' do
      versions = [
        { oid: "C006", time: Time.parse("2025-02-05 19:49:00 +0100") },
        { oid: "C003", time: Time.parse("2025-02-05 19:03:00 +0100") }
      ]
      @api.expects(:stored_versions).with('sw5', group: nil).returns(versions)
      @api.expects(:stored_diff).with('sw5', 'C006', 'C006', group: nil).returns({ patch: '', stat: [0, 0] })

      get '/node/version/diffs?node=sw5&oid=C006&epoch=1738781340&num=2&oid2=C006'
      _(last_response.ok?).must_equal true
      body = last_response.body
      _(body).must_match(%r{<option value="C006" selected>Version 2 \(.* ago\)</option>\s*<option value="C003">Version 1 \(})
      _(body).must_include "<div class=\"diffs_new\"><div>No diff available</div></div>"
      _(body).must_include 'Diff version 2 - 2 for node'
    end

    it 'shows "No diff available" for an unknown oid2 without calling get_diff' do
      versions = [{ oid: "C006", time: Time.parse("2025-02-05 19:49:00 +0100") }]
      @api.expects(:stored_versions).with('sw5', group: nil).returns(versions)
      @api.expects(:stored_diff).never

      get '/node/version/diffs?node=sw5&oid=C006&epoch=1738781340&num=1&oid2=C999'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_include "<div class=\"diffs_new\"><div>No diff available</div></div>"
      _(last_response.body).wont_include ' selected'
    end

    it 'shows "No diff available" when the version is not found' do
      @api.expects(:stored_versions).with('sw5', group: nil).raises(Oxidized::ConfigNotFound, 'no configuration')
      @api.expects(:stored_diff).with('sw5', 'C006', nil, group: nil).raises(Oxidized::VersionNotFound)

      get '/node/version/diffs?node=sw5&oid=C006&epoch=1738781340&num=1'
      _(last_response.status).must_equal 200
      _(last_response.body).must_include "<div class=\"diffs_new\"><div>No diff available</div></div>"
    end

    it 'shows "No diff available" with oid2 for a node without stored configuration' do
      @api.expects(:stored_versions).with('sw5', group: nil).raises(Oxidized::ConfigNotFound, 'no configuration')
      @api.expects(:stored_diff).never

      get '/node/version/diffs?node=sw5&oid=C006&epoch=1738781340&num=1&oid2=C003'
      _(last_response.status).must_equal 200
      _(last_response.body).must_include "<div class=\"diffs_new\"><div>No diff available</div></div>"
    end

    it 'passes nil group to get_diff for ungrouped nodes' do
      @versions = [
        { oid: "C006", time: Time.parse("2025-02-05 19:49:00 +0100") },
        { oid: "C003", time: Time.parse("2025-02-05 19:03:00 +0100") }
      ]
      @diff = { patch: "diff --git a/sw5 b/sw5\nsome diff\n", stat: [1, 1] }

      # Explicitly assert nil is passed, not '' — empty string would resolve
      # to wrong git path in oxidized's yield_repo_and_path
      @api.expects(:stored_versions).with('sw5', group: nil).returns(@versions)
      @api.expects(:stored_diff).with('sw5', 'C006', nil, group: nil).returns(@diff)

      get '/node/version/diffs?node=sw5&oid=C006&epoch=1738781340&num=2'
      _(last_response.ok?).must_equal true
    end

    it 'returns 404 with an error message when the node is not found' do
      @api.expects(:stored_versions).with('sw12', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:stored_versions).with('sw12', group: :any).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:stored_diff).never

      get '/node/version/diffs?node=sw12&oid=C006&epoch=1738781340&num=2'
      _(last_response.status).must_equal 404
      _(last_response.body).must_include '<div class="alert alert-warning">Node not found: sw12</div>'
    end

    it 'returns 400 when oid is missing' do
      @api.expects(:stored_versions).never
      @api.expects(:stored_diff).never

      get '/node/version/diffs?node=sw5&group='
      _(last_response.status).must_equal 400
      _(last_response.body).must_include '<div class="alert alert-warning">Missing parameter oid</div>'
    end
  end
end
