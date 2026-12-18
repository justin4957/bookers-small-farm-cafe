defmodule BookersSmallFarmCafe.SourceCatalog do
  @moduledoc """
  The default reading list: public RSS/Atom feeds and APIs from intelligence,
  security and strategic-forecasting publishers worldwide.

  Every entry was checked to return a parseable, current feed on 2026-12-18.
  Publishers that refused automated readers (HTTP 403) were left out rather
  than scraped: CSIS, Chatham House, ISW, the Bulletin of the Atomic
  Scientists, RSIS, East Asia Forum, CIGI, IFRI, Clingendael, Jamestown, the
  Al Jazeera Centre for Studies, the Middle East Institute and the Washington
  Institute. CFR, RUSI, SIPRI, Brookings, Carnegie, the Wilson Center, ORF,
  NATO, SWP and EEAS had no working public feed; ISPI's feed was empty and
  INSS's had not updated since 2025.

  Extra sources can be added without code changes through the
  `:extra_sources` application setting (a list of `Source` structs or keyword
  lists with the same keys).
  """

  alias BookersSmallFarmCafe.Source

  # {id, name, feed url, category, region}
  @feed_sources [
    # Think tanks & policy research
    {"rand", "RAND Corporation", "https://www.rand.org/pubs/new.xml", :think_tank,
     "North America"},
    {"rand-news", "RAND News", "https://www.rand.org/news/press.xml", :think_tank,
     "North America"},
    {"atlantic-council", "Atlantic Council", "https://www.atlanticcouncil.org/feed/", :think_tank,
     "North America"},
    {"stimson", "Stimson Center", "https://www.stimson.org/feed/", :think_tank, "North America"},
    {"hudson", "Hudson Institute", "https://www.hudson.org/rss.xml", :think_tank,
     "North America"},
    {"gmf", "German Marshall Fund", "https://www.gmfus.org/rss.xml", :think_tank,
     "Transatlantic"},
    {"crisis-group", "International Crisis Group", "https://www.crisisgroup.org/rss", :think_tank,
     "Global"},
    {"ecfr", "European Council on Foreign Relations", "https://ecfr.eu/feed/", :think_tank,
     "Europe"},
    {"euiss", "EU Institute for Security Studies", "https://www.iss.europa.eu/rss.xml",
     :think_tank, "Europe"},
    {"elcano", "Elcano Royal Institute", "https://www.realinstitutoelcano.org/en/feed/",
     :think_tank, "Europe"},
    {"osw", "Centre for Eastern Studies (OSW)", "https://www.osw.waw.pl/en/rss.xml", :think_tank,
     "Europe"},
    {"icds", "International Centre for Defence and Security (ICDS)", "https://icds.ee/en/feed/",
     :think_tank, "Europe"},
    {"riddle", "Riddle Russia", "https://ridl.io/feed/", :think_tank, "Russia & Eurasia"},
    {"lowy", "Lowy Institute, The Interpreter",
     "https://www.lowyinstitute.org/the-interpreter/rss.xml", :think_tank, "Asia-Pacific"},
    {"aspi", "ASPI, The Strategist", "https://www.aspistrategist.org.au/feed/", :think_tank,
     "Asia-Pacific"},
    {"fulcrum", "ISEAS, Fulcrum", "https://fulcrum.sg/feed/", :think_tank, "Asia-Pacific"},
    {"gateway-house", "Gateway House", "https://www.gatewayhouse.in/feed/", :think_tank,
     "South Asia"},
    # Defense & security
    {"war-on-the-rocks", "War on the Rocks", "https://warontherocks.com/feed/", :defense_security,
     "North America"},
    {"defense-one", "Defense One", "https://www.defenseone.com/rss/all/", :defense_security,
     "North America"},
    {"breaking-defense", "Breaking Defense", "https://breakingdefense.com/feed/",
     :defense_security, "North America"},
    {"the-war-zone", "The War Zone", "https://www.twz.com/feed", :defense_security, "Global"},
    {"modern-war-institute", "Modern War Institute", "https://mwi.westpoint.edu/feed/",
     :defense_security, "North America"},
    {"small-wars-journal", "Small Wars Journal", "https://smallwarsjournal.com/feed/",
     :defense_security, "North America"},
    {"arms-control-wonk", "Arms Control Wonk", "https://www.armscontrolwonk.com/feed/",
     :defense_security, "Global"},
    {"cipher-brief", "The Cipher Brief", "https://www.thecipherbrief.com/feed", :defense_security,
     "North America"},
    {"just-security", "Just Security", "https://www.justsecurity.org/feed/", :defense_security,
     "North America"},
    {"lawfare", "Lawfare", "https://www.lawfaremedia.org/feeds/articles", :defense_security,
     "North America"},
    # Foreign affairs & diplomacy
    {"foreign-affairs", "Foreign Affairs", "https://www.foreignaffairs.com/rss.xml",
     :foreign_affairs, "North America"},
    {"foreign-policy", "Foreign Policy", "https://foreignpolicy.com/feed/", :foreign_affairs,
     "North America"},
    {"responsible-statecraft", "Responsible Statecraft",
     "https://responsiblestatecraft.org/feed/", :foreign_affairs, "North America"},
    {"geopolitical-monitor", "Geopolitical Monitor", "https://www.geopoliticalmonitor.com/feed/",
     :foreign_affairs, "Global"},
    {"the-diplomat", "The Diplomat", "https://thediplomat.com/feed/", :foreign_affairs,
     "Asia-Pacific"},
    {"asia-times", "Asia Times", "https://asiatimes.com/feed/", :foreign_affairs, "Asia-Pacific"},
    {"scmp-china", "South China Morning Post, China", "https://www.scmp.com/rss/4/feed",
     :foreign_affairs, "Asia-Pacific"},
    {"sixth-tone", "Sixth Tone", "https://www.sixthtone.com/rss", :foreign_affairs,
     "Asia-Pacific"},
    {"japan-forward", "Japan Forward", "https://japan-forward.com/feed/", :foreign_affairs,
     "Asia-Pacific"},
    {"meduza", "Meduza (English)", "https://meduza.io/rss/en/all", :foreign_affairs,
     "Russia & Eurasia"},
    {"african-arguments", "African Arguments", "https://africanarguments.org/feed/",
     :foreign_affairs, "Africa"},
    # Governments & multilateral bodies
    {"un-news-peace-security", "UN News, Peace and Security",
     "https://news.un.org/feed/subscribe/en/news/topic/peace-and-security/feed/rss.xml",
     :government, "Global"},
    {"uk-fcdo", "UK Foreign, Commonwealth & Development Office",
     "https://www.gov.uk/government/organisations/foreign-commonwealth-development-office.atom",
     :government, "Europe"},
    {"uk-mod", "UK Ministry of Defence",
     "https://www.gov.uk/government/organisations/ministry-of-defence.atom", :government,
     "Europe"},
    # Open-source investigation
    {"bellingcat", "Bellingcat", "https://www.bellingcat.com/feed/", :osint, "Global"},
    # Geoeconomics
    {"piie", "Peterson Institute for International Economics",
     "https://www.piie.com/rss/update.xml", :economics, "Global"},
    # Forecasting
    {"good-judgment", "Good Judgment", "https://goodjudgment.com/feed/", :forecasting, "Global"},
    {"sentinel", "Sentinel Global Risks Watch", "https://blog.sentinel-team.org/feed",
     :forecasting, "Global"}
  ]

  @api_sources [
    %Source{
      id: "metaculus",
      name: "Metaculus",
      url: "https://www.metaculus.com/api/posts/?limit=40&order_by=-published_at&statuses=open",
      category: :forecasting,
      format: :metaculus,
      region: "Global"
    }
  ]

  @default_sources Enum.map(@feed_sources, fn {id, name, url, category, region} ->
                     %Source{id: id, name: name, url: url, category: category, region: region}
                   end) ++ @api_sources

  @doc "The built-in reading list."
  @spec default_sources() :: [Source.t()]
  def default_sources, do: @default_sources

  @doc "Built-in sources plus any configured under `:extra_sources`."
  @spec all_sources() :: [Source.t()]
  def all_sources do
    extra_sources =
      :bookers_small_farm_cafe
      |> Application.get_env(:extra_sources, [])
      |> Enum.map(&to_source/1)

    @default_sources ++ extra_sources
  end

  @doc "Keeps only the sources whose id is in `source_ids` (all sources when the list is empty)."
  @spec select([Source.t()], [String.t()]) :: [Source.t()]
  def select(sources, []), do: sources

  def select(sources, source_ids) do
    wanted_ids = MapSet.new(source_ids)
    Enum.filter(sources, &MapSet.member?(wanted_ids, &1.id))
  end

  defp to_source(%Source{} = source), do: source
  defp to_source(source_fields) when is_list(source_fields), do: struct!(Source, source_fields)
end
