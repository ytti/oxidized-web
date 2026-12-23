# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]
This release needs oxidized >= 1.0.0 (`Oxidized::Extensions::API`).

### Added
- `/node/show/<group>/<node>` shows a node of a group; the node list links to it. `/node/next/<group>/<node>` queues only the node of this group (@robertcheramy)

### Changed
- The theme defaults to the system appearance; the theme button cycles between auto, light and dark.
- Use the extension API of oxidized (`Oxidized::Extensions::API`) instead of its internal node list (@robertcheramy)
- The path of a node in a URL is its full name: without a group, the node without group is used, else the node in any group. When the node name only exists in several groups, it returns 400 with an error message, except `/node/next/<node>`, which then queues the node in every group. The config search and `mtime_from_versions` read each node in its own group (@robertcheramy)
- The deprecated configuration `rest` with a port only (e.g. `rest: 8888`) listens on `127.0.0.1` instead of all interfaces. To listen on all interfaces, migrate to `extensions.oxidized-web` with `listen: '[::]'` or `listen: 0.0.0.0` (@robertcheramy)
- `/node/fetch` returns 404 with "No configuration stored" for a node without a stored configuration, `/node/version/view` returns 404 for an unknown version (the output git used to return the text "version not found" with 200), and 501 when the output does not support the request (@robertcheramy)
- `/nodes/stats`: the nodes are listed by their full name (`group/name`), so that nodes with the same name in several groups are all shown. `/nodes/stats.json` returns the counters, the history and the mtimes of each node instead of an unusable object description (@robertcheramy)

### Deprecated

### Removed
- `/reload?node=<node>` no longer reloads a single node from the source: oxidized only reloads the whole node list. The parameter `node` is ignored and logs a warning (@robertcheramy)
- `Oxidized::API::Web.parse_legacy_configuration` and `parse_new_configuration`: oxidized converts the deprecated `rest` configuration itself (@robertcheramy)

### Fixed

### Security


## [0.19.0 – 2026-12-01]
This release replaces the HAML templates with ERB templates that escape HTML by default and fixes several security issues (XSS, ReDoS in the config search, leaking node vars). The config search shows matching lines with context, the user interface has been reworked, and Ruby 3.0 and 3.1 are deprecated. Many API errors now return 400 or 404 instead of a 500; API clients should check the changes below.

### Added
- Configuration option `mtime_from_versions`: show the time of the newest version as last change of a node in the node list, when oxidized does not know it (e.g. after a restart). Also sets `mtime` in `/nodes.json`. See [docs/configuration.md](docs/configuration.md) (@zaits07)
- Security regression tests for XSS prevention in node name, version, diff, stats views and HTML escaping of device config content (@mattimustang, @robertcheramy)
- Config search results show matching lines with two lines of context, line numbers and highlighted matches. Overlapping or touching context windows are merged into a single snippet (@bpbp-boop, @robertcheramy)
- Search form on the results page, with options to search for literal text instead of a regular expression, to search case-insensitively and to set the number of snippets per node (@bpbp-boop)
- AGENTS.md: add guidance for AI coding agents, and CONTRIBUTING.md with the AI contribution policy (@robertcheramy)

### Changed
- Update web libraries to the latest versions (@robertcheramy)
- Nodes and stats pages: rename the table search to "Filter" and move the "Reset filter" button next to the filter box (@robertcheramy)
- Nodes and stats pages: move the "Column visibility" button into the table controls, next to the page length (@robertcheramy)
- Nodes and stats pages: center the column "Last Status" (@robertcheramy)
- Move the "Refresh page" button into the navigation bar, next to the theme toggle, as an icon without text (@robertcheramy)
- Move the button "Reload node list from source backend" from the nodes page to a new admin page (@robertcheramy)
- The gem only contains the files needed at runtime and the documentation (@robertcheramy)
- Encode JSON output with the standard library instead of Sinatra's json helper (@robertcheramy)
- Dependencies: require Oxidized >= 0.38.0 to support puma 8, and allow puma 8 and json 3 (@robertcheramy)
- Config search returns 400 with an error message on an invalid regular expression instead of an empty result (@bpbp-boop)
- API: `/nodes/conf_search.json` returns additional fields per node (`match_count`, `truncated` and the snippets in `matches`), and errors as `{ "error": "<message>" }` with status 400 (@bpbp-boop, @robertcheramy)
- API: `/node/show`, `/node/next`, `/node/fetch` and `/node/version` (including `view` and `diffs`) return 404 with the message `Node not found: <node>` for an unknown node. `/node/fetch` returned 200 with the error message before, the other routes a 500. Fixes: #485 (@robertcheramy)
- API: `/node/version.json` returns `[]` instead of `["node not found"]` when the versions of a node cannot be read (@robertcheramy)
- Split webapp.rb into smaller files: helpers in `lib/oxidized/web/helpers/` and routes as Sinatra extensions in `lib/oxidized/web/routes/`. No functional change (@robertcheramy)
- Replace the HAML templates with ERB templates rendered by Erubi, which escapes HTML by default (@robertcheramy)
- Escape device configurations and diffs when rendering the page instead of encoding them in advance (@robertcheramy)
- Show the column "Total Runs" on the stats page by default (@robertcheramy)
- Log the oxidized-web version at startup (@robertcheramy)

### Deprecated
- Ruby 3.0 and 3.1 are deprecated, removal is planned for June 2028, see [docs/deprecated.md](docs/deprecated.md) (@robertcheramy)
- The legacy configuration `rest` is listed as deprecated, removal is planned for April 2027 together with oxidized, see [docs/deprecated.md](docs/deprecated.md) (@robertcheramy)

### Removed
- Dependencies on `haml` and `htmlentities`; the templates are now rendered by the new dependency `erubi` (@robertcheramy)
- The `X-UA-Compatible` meta tag (@robertcheramy)

### Fixed
- `/nodes.text`, `/nodes/stats.text`, `/nodes/conf_search.text` and `/node/version.text` render the HTML page instead of returning a 500, as their data cannot be shown as text (@robertcheramy)
- `PUT /node/next` accepts a JSON body without the content type `application/json`, treats an empty body as no commit information and returns 400 on an invalid body instead of a 500 (@robertcheramy)
- `/node/version` and `/node/version/diffs` no longer return a 500 when the git or gitcrypt output cannot read the versions of a node (e.g. a repository without a commit). The versions page shows an empty list and the diff page "No diff available" (@robertcheramy)
- `/node/version/view` and `/node/version/diffs` return 400 when the parameter `oid` is missing instead of a 500 (@robertcheramy)
- JSON output of configurations that are not UTF-8 converts them to UTF-8 instead of returning a 500; binary data is replaced by a message (@robertcheramy)
- `NoMethodError` when the parameter `group` is absent from `/node/version/view` and `/node/version/diffs` requests (@makaiver)
- `NoMethodError` and `RegexpError` crashes (500) on `/node/version`, `/nodes/conf_search` and in `route_parse` when params are missing or contain a malformed regex. Missing params return empty results (@makaiver)
- Config search with non-ASCII characters (e.g. UTF-8 or Latin1); binary or missing configs are skipped. Fixes: #469 (@janegilv, @robertcheramy)
- URL-encode node names, groups and models in links and redirects, so that names with characters like `#`, `&`, `+`, `%`, `?` or spaces work (@robertcheramy)
- Stats page: compute the average run time over the runs kept in the history, count all failure types (not only `no_connection`) for the last failure and the average, and show a failure rate of 0% instead of NaN and `never` as last failure for nodes that did not run yet (@robertcheramy)
- Show the node status in the node list and on the stats page as an icon with a distinct shape per status instead of a colored square, so that it is readable with color vision deficiencies. Fixes: #446 (@robertcheramy)
- `ArgumentError: U_STRING_NOT_TERMINATED_WARNING` when converting empty text to UTF-8. An empty diff shows "No diff available" (@robertcheramy)
- Diff page: preselect the version currently diffed against in the version selection. Fixes: #396 (@robertcheramy)

### Security
- Fix XSS vulnerability (CWE-79) by escaping HTML globally in the templates; user-controlled values in node names, group names, model names, and URL parameters are now HTML-escaped in all templates (@mattimustang)
- Config search aborts with 400 when a regular expression takes more than one second on a config, to protect against ReDoS. Needs Ruby >= 3.2 (@robertcheramy)
- Config search aborts with 400 when the whole search takes more than 30 seconds (@robertcheramy)
- `hide_node_vars` also hides the vars in `/nodes.json` and `/nodes/<group|model>/<value>.json`; they were returned unfiltered before (@robertcheramy)
- Internal errors show an error page `Internal Server Error` instead of a debug page with backtrace. The error is logged in the oxidized log (@robertcheramy)


## [0.18.1 – 2026-01-19]
Maintenance release to update dependencies.

### Changed
- Reintroduce support for ruby 3.0 / see Oxidized Issue #3688 (@robertcheramy)
- Update web libraries to the latest versions (@robertcheramy)
- Fix Gem policy to automatic update minor versions (@robertcheramy)


## [0.18.0 – 2025-12-03]
It's finally here - dark mode. Enjoy!

### Added
- Support for dark mode (@robertcheramy)

### Changed
- Dependency on Oxidized => 0.34.1 to support future Oxidized releases (@robertcheramy)
- Update web libraries to the latest versions (@robertcheramy)
- Allow latest gems versions (@robertcheramy)
- Limit Haml gem to < 7.0.0, as it doesn't support Ruby 3.1 (@robertcheramy)
- Allow enumeration of nodes contained in the `default` group (@oogali)

### Fixed
- Remove redundant dependency on bundler producing a CI failure on ruby-head (@robertcheramy)


## [0.17.1 – 2025-08-01]
### Changed
- Dependency on Oxidized 0.34.1 (@robertcheramy)

### Fixed
- Hide node vars works with Oxidized > 0.34.1 (@robertcheramy)


## [0.17.0 – 2025-07-18]
### Added
- Documentation of the configuration (@robertcheramy)

### Changed
- Update weblibs to the latest versions (@robertcheramy)
- Depend on oxidized 0.34.0 (configuration of oxidized web as an extension) (@robertcheramy)
- Use JSON to format the node metadata in /node/show (@robertcheramy)

### Fixed
- Run puma directly, so that it does not rename the oxidized process. Fixes: 349 (@robertcheramy)
- Display local time correctly and use epoch as timestamps in the URLs. Fixes: #258 and #356 (@robertcheramy)
- Hide node vars when listed in the configuration entry hide_node_vars. Fixes: #344 (@robertcheramy)
- /node/next/: Prefer JSON.parse over JSON.load (@robertcheramy)


## [0.16.0 - 2025-03-25]
This release introduces the possibility for an extended configuration of
oxidized-web in the oxidized configuration file. Oxidized versions after 0.32.2
will only work with oxidized-web version 0.16.0 or later.

### Changed
- Allow connection to any virtual hosts + prepare extended configuration to specify which vhosts to accept. Fixes #298 (@robertcheramy)

### Fixed
- the table preferences (pagelength, column visibility, search) are stored in the local browser cache. Fixes #315 #314 #265 #211 (@robertcheramy)
- Update "refresh" and "Update node list" to more meaningful texts (@robertcheramy)

## [0.15.1 – 2025-02-20]
This patch release fixes javascript errors.

### Fixed
- Fix javascript not working (@robertcheramy)

## [0.15.0 – 2025-02-17]
This release fixes a security issue on the RANCID migration page.
A non-authenticated user could gain control over the Linux user running
oxidized-web. The RANCID migration page was already deprecated in version
0.14.0, so it has been completely removed in this new version.
Thank you to Jon O'Reilly and Jamie Riden from NetSPI for discovering and
reporting this security issue!

### Changed
- Update datatables.net to 2.2.2 and datatables.net-buttons to 3.2.2 (@robertcheramy)
- remove the RANCID migration page (@robertchreamy)
- dependency on oxidized 0.31  (@robertchreamy)
- Update datatables.net to 2.2.1 and datatables.net-buttons to 3.2.1 (@robertcheramy)

### Fixed
- #302: group name containing a '/' produced a Sinatra error (@robertcheramy)


## [0.14.0 - 2024-06-28]

### Added
- CHANGELOG.md created (@robertchreamy)
- First minitest: get / (@robertchreamy)
- docs/development.md created (@robertchreamy)
- weblibs are maintained with npm (@robertchreamy)
- display Oxidized-web version in the footer (@robertcheramy)

### Changed
- gem dependencies updated (@robertchreamy)
- support for ruby 3.0 dropped (@robertchreamy)
- #215: weblibs (jQuery, bootstrap, datatables.net) updated (@robertchreamy)
- the web design follows where possible bootstrap without specific css (@robertchreamy)
- deprecating the RANCID migration page (@robertchreamy)

### Fixed
- #232: escape_once not supported in haml 6.0 (@robertchreamy)
- #253: deprecated sass dependency dropped (@robertchreamy)
- rubocop warnings fixed (@robertchreamy)
- #234: removed link to not working live demo (@robertchreamy)
- group name containing a '/' producing a Sinatra error (@robertcheramy)
