# frozen_string_literal: true
# 우아문화유산: 종류 × 지역 목록 페이지
require_relative 'cat_pages'

module WooaCatSite
  KINDS = {
    '향토' => ['heritage', '향토문화유산'],
    '박물관' => ['museum', '박물관·미술관'],
    '무료박물관' => ['free-museum', '무료 박물관·미술관'],
    '관광지' => ['spot', '관광지'],
    '안내소' => ['tourinfo', '관광안내소']
  }.freeze

  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      items = load_items(site, 'heritage', 'heritageName') { |r| [['향토'], r['kind'], [r['makePd'], r['intro']]] }
      items += load_items(site, 'museum', 'museumName') do |r|
        free = r['adultCharge'].to_s.strip == '0'
        fee = free ? '무료' : (r['adultCharge'].to_i.positive? ? "성인 #{WooaHub.comma(r['adultCharge'].to_i)}원" : '')
        [free ? %w[박물관 무료박물관] : ['박물관'], "#{r['type']} 박물관·미술관", [fee, r['intro']]]
      end
      items += load_items(site, 'spot', 'spotName') { |r| [['관광지'], r['type'], [r['intro']]] }
      items += load_items(site, 'info', 'infoName') { |r| [['안내소'], '관광안내소', [r['location'], r['intro']]] }
      return if items.empty?

      builder = WooaCat::Builder.new(site, items, conf)
      n = builder.build
      site.pages.each do |page|
        sido = page.data['do_name']
        next unless sido && page.data['layout'].to_s.end_with?('region')

        page.data['catLinks'] = builder.links_for(sido)
      end
      Jekyll.logger.info 'CatGenerator:', "종류×지역 페이지 #{n}개"
    end

    private

    def load_items(site, file, name_key)
      path = File.join(site.source, "_rawdata/#{file}.json")
      return [] unless File.exist?(path)

      lots = WooaCat.lot_index(site.source, "_rawdata/#{file}_raw.json")
      JSON.parse(File.read(path, encoding: 'utf-8')).reject { |r| r['slug'].to_s.empty? }.map do |r|
        cats, sub, texts = yield(r)
        text = texts.map { |t| t.to_s.gsub(/<[^>]+>/, ' ').gsub(/\s+/, ' ').strip }.reject(&:empty?).join(' · ')
        { name: r[name_key], url: "/#{file}/#{r['slug']}/", cats: cats, sido: r['doShort'], city: r['sigungu'].to_s,
          dong: WooaCat.jibun_dong(lots[[r['lat'].to_s, r['lng'].to_s]], r['addr']), addr: r['addr'],
          phone: r['tel'].to_s, sub: sub.to_s, extra: text.length > 120 ? "#{text[0, 120]}…" : text }
      end
    end

    def conf
      {
        slugs: KINDS.to_h { |c, v| [c, v[0]] },
        labels: KINDS.to_h { |c, v| [c, v[1]] },
        title_tail: '위치·안내',
        index_title: '지역별 문화유산·박물관·관광지 찾기',
        index_lead: '종류를 고르면 시도, 시군구, 동네별로 향토문화유산, 박물관·미술관, 관광지, 관광안내소를 볼 수 있습니다.',
        source: '지방자치단체 공공데이터(향토문화유산·박물관미술관·관광지·관광안내소 표준데이터) 기준입니다. 관람 시간과 요금은 바뀔 수 있으니 방문 전에 확인하세요.',
        stats: method(:stats),
        faq: [
          ['방문 전에 확인할 것은?', '휴관일, 관람 시간, 요금, 주차 가능 여부를 운영 기관에 확인하세요. 사유지에 있는 유산은 출입이 제한될 수 있습니다.']
        ]
      }
    end

    def stats(list, _cat)
      kinds = WooaHub.tally(list.map { |i| i[:sub] })
      lines = []
      lines << "구분: #{kinds.first(4).map { |k, n| "#{k} #{WooaHub.comma(n)}곳" }.join(', ')}" unless kinds.empty?
      with_phone = list.count { |i| !i[:phone].empty? }
      lines << "전화번호가 공개된 곳: #{WooaHub.comma(with_phone)}곳" if with_phone.positive?
      return '' if lines.empty?

      %(<ul class="hub-facts">#{lines.map { |l| "<li>#{WooaHub.h(l)}</li>" }.join}</ul>)
    end
  end
end
