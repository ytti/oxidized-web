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

  describe 'get /nodes/stats' do
    it 'shows the statistics of each node in the html view' do
      t = Time.parse('2025-02-05 19:49:00 +0100')

      @api.stubs(:node_stats).returns(
        [
          { name: 'sw5', group: nil, counter: { success: 2, no_connection: 1 },
            history: { success: [{ end: t, time: 2.0 }, { end: t + 60, time: 4.0 }],
                       no_connection: [{ end: t - 60, time: 1.0 }] },
            mtimes: [] },
          { name: 'sw6', group: nil, counter: { no_connection: 2 },
            history: { no_connection: [{ end: t, time: 3.0 }, { end: t, time: 5.0 }] }, mtimes: [] }
        ]
      )

      get '/nodes/stats'

      _(last_response.ok?).must_equal true
      body = last_response.body
      _(body).must_include 'id="statsTable"'
      _(body).must_match(%r{<td>sw5</td>\s*<td>3</td>\s*<td>1</td>\s*<td>33.33%</td>\s*<td>2.33</td>})
      _(body).must_include '<span class="visually-hidden">success</span>'
      _(body).must_include '<i class="bi bi-check-circle-fill text-success" title="success" aria-hidden="true"></i>'
      _(body).must_match(%r{<td(?=[^>]*\bclass="time")(?=[^>]*\bepoch="1738781400")[^>]*>2025-02-05 19:50:00 \+0100</td>})
      _(body).must_match(%r{<td(?=[^>]*\bclass="time")(?=[^>]*\bepoch="1738781280")[^>]*>2025-02-05 19:48:00 \+0100</td>})

      _(body).must_match(%r{<tr class="danger">\s*<td>sw6</td>\s*<td>2</td>\s*<td>2</td>\s*<td>100.00%</td>\s*<td>4.00</td>})
      _(body).must_include '<span class="visually-hidden">no_connection</span>'
      _(body).must_match(%r{<td(?=[^>]*\bclass="time")(?=[^>]*\bepoch="0")[^>]*>never</td>})
    end

    it 'renders the html view for the format text' do
      @api.stubs(:node_stats).returns([{ name: 'sw5', group: nil, counter: {}, history: {}, mtimes: [] }])

      get '/nodes/stats.text'

      _(last_response.ok?).must_equal true
      _(last_response.content_type).must_include 'text/html'
      _(last_response.body).must_include 'id="statsTable"'
    end

    it 'shows the full name of nodes in a group' do
      @api.stubs(:node_stats).returns(
        [
          { name: 'sw5', group: 'site1', counter: {}, history: {}, mtimes: [] },
          { name: 'sw5', group: 'site2', counter: {}, history: {}, mtimes: [] }
        ]
      )

      get '/nodes/stats'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include '<td>site1/sw5</td>'
      _(last_response.body).must_include '<td>site2/sw5</td>'
    end

    it 'returns the statistics as JSON' do
      t = Time.utc(2025, 2, 5, 18, 49)
      @api.stubs(:node_stats).returns(
        [{ name: 'sw5', group: 'site1', counter: { success: 1 },
           history: { success: [{ start: t - 2, end: t, time: 2.0 }] }, mtimes: [t] }]
      )

      get '/nodes/stats.json'

      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal(
        { 'site1/sw5' => { 'counter' => { 'success' => 1 },
                           'history' => { 'success' => [{ 'start' => (t - 2).to_s, 'end' => t.to_s, 'time' => 2.0 }] },
                           'mtimes' => [t.to_s] } }
      )
    end
  end
end
