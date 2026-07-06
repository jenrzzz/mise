require "net/http"

module RecipeAI
  # Fetches a recipe page and boils it down to readable text for extraction.
  module UrlFetcher
    MAX_REDIRECTS = 5
    MAX_TEXT_LENGTH = 40_000
    STRIPPED_NODES = "script, style, noscript, svg, iframe, form, nav, footer, header".freeze

    module_function

    def fetch(url)
      response = get_with_redirects(url)
      to_text(response.body)
    end

    def get_with_redirects(url, hops_left = MAX_REDIRECTS)
      raise ExtractionError, "That link redirected too many times" if hops_left.zero?

      uri = URI.parse(url)
      raise ExtractionError, "Only http(s) links are supported" unless uri.is_a?(URI::HTTP)

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                 open_timeout: 10, read_timeout: 20) do |http|
        http.get(uri.request_uri, { "User-Agent" => "Mise/1.0 (recipe importer)" })
      end

      case response
      when Net::HTTPRedirection
        get_with_redirects(URI.join(url, response["location"]).to_s, hops_left - 1)
      when Net::HTTPSuccess
        response
      else
        raise ExtractionError, "Couldn't fetch that page (HTTP #{response.code})"
      end
    rescue SocketError, Timeout::Error, Errno::ECONNREFUSED, Errno::ECONNRESET, OpenSSL::SSL::SSLError => e
      raise ExtractionError, "Couldn't reach that page: #{e.message}"
    end

    def to_text(html)
      doc = Nokogiri::HTML(html)

      # Recipe sites usually carry clean structured data; feed it to the model first
      structured = doc.css("script[type='application/ld+json']").map(&:text).join("\n")

      doc.css(STRIPPED_NODES).each(&:remove)

      body = (doc.at_css("main") || doc.at_css("article") || doc.at_css("body") || doc)
        .text.gsub(/[ \t]+/, " ").gsub(/\n{3,}/, "\n\n").strip

      [ structured, body ].reject(&:blank?).join("\n\n").first(MAX_TEXT_LENGTH)
    end
  end
end
