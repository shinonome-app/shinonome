# frozen_string_literal: true

# Handling Kana characters and Kana columns
class Kana
  class Error < StandardError
  end

  ROMA2KANA_CHARS = { a: 'あいうえお',
                      ka: 'かきくけこ',
                      sa: 'さしすせそ',
                      ta: 'たちつてと',
                      na: 'なにぬねの',
                      ha: 'はひふへほ',
                      ma: 'まみむめも',
                      ya: 'やゆよ',
                      ra: 'らりるれろ',
                      wa: 'わをん',
                      zz: '' }.freeze

  ROMA2KANA = { a: 'あ', i: 'い', u: 'う', e: 'え', o: 'お',
                ka: 'か', ki: 'き', ku: 'く', ke: 'け', ko: 'こ',
                sa: 'さ', si: 'し', su: 'す', se: 'せ', so: 'そ',
                ta: 'た', ti: 'ち', tu: 'つ', te: 'て', to: 'と',
                na: 'な', ni: 'に', nu: 'ぬ', ne: 'ね', no: 'の',
                ha: 'は', hi: 'ひ', hu: 'ふ', he: 'へ', ho: 'ほ',
                ma: 'ま', mi: 'み', mu: 'む', me: 'め', mo: 'も',
                ya: 'や', yu: 'ゆ', yo: 'よ',
                ra: 'ら', ri: 'り', ru: 'る', re: 'れ', ro: 'ろ',
                wa: 'わ', wo: 'を', nn: 'ん',
                zz: nil }.freeze

  # かなのページ (か、き、… と「その他」) への振り分け。現行サイト (www.aozora.gr.jp) の規則で、
  # 旧システムの getKanaQuery と同じ: 読み (sortkey) が濁音、半濁音、カタカナで始まるものは、
  # 清音のひらがなのページに載せる (「ぱんとまいむ」「ハ…」は「は」)。
  # komadome-rs (generator/kana.rs) と同じ規則。変えるときは両方を変える。
  KANA_VARIANTS = {
    'あ' => 'あア', 'い' => 'いイ', 'う' => 'うウヴ', 'え' => 'えエ', 'お' => 'おオ',
    'か' => 'かがカガ', 'き' => 'きぎキギ', 'く' => 'くぐクグ', 'け' => 'けげケゲ', 'こ' => 'こごコゴ',
    'さ' => 'さざサザ', 'し' => 'しじシジ', 'す' => 'すずスズ', 'せ' => 'せぜセゼ', 'そ' => 'そぞソゾ',
    'た' => 'ただタダ', 'ち' => 'ちぢチヂ', 'つ' => 'つづツヅ', 'て' => 'てでテデ', 'と' => 'とどトド',
    'な' => 'なナ', 'に' => 'にニ', 'ぬ' => 'ぬヌ', 'ね' => 'ねネ', 'の' => 'のノ',
    'は' => 'はばぱハバパ', 'ひ' => 'ひびぴヒビピ', 'ふ' => 'ふぶぷフブプ', 'へ' => 'へべぺヘベペ', 'ほ' => 'ほぼぽホボポ',
    'ま' => 'まマ', 'み' => 'みミ', 'む' => 'むム', 'め' => 'めメ', 'も' => 'もモ',
    'や' => 'やヤ', 'ゆ' => 'ゆユ', 'よ' => 'よヨ',
    'ら' => 'らラ', 'り' => 'りリ', 'る' => 'るル', 'れ' => 'れレ', 'ろ' => 'ろロ',
    'わ' => 'わワ', 'を' => 'をヲ', 'ん' => 'んン'
  }.freeze

  # 読みの先頭の開きかぎ括弧。現行サイトは読み飛ばす (「「うえにすにしす」かいせつ」は「う」)
  LEADING_QUOTES = '“「『'

  # どれかのかなで始まる読みの正規表現 (PostgreSQL)。一致しない読みが「その他」
  ANY_KANA_PATTERN = "^[#{LEADING_QUOTES}]*[あいうえおか-もやゆよら-ろわをんアイウエオカ-モヤユヨラ-ロワヲンヴ]".freeze

  # char (清音のひらがな) のページに載る読みの正規表現 (PostgreSQL)。ページのない文字なら nil
  def self.sortkey_pattern(char)
    variants = KANA_VARIANTS[char]
    variants && "^[#{LEADING_QUOTES}]*[#{variants}]"
  end

  # 読みが載るページのかな (清音のひらがな)。「その他」なら nil
  def self.of_sortkey(sortkey)
    first = sortkey.to_s.each_char.find { |c| LEADING_QUOTES.exclude?(c) }
    first && KANA_VARIANTS.find { |_, variants| variants.include?(first) }&.first
  end

  # char のページに載る sortkey を選ぶ、正規表現と向き。[pattern, matches] を返す:
  # matches が true なら pattern に一致するもの、false なら一致しないもの (「その他」と空 = かな以外)。
  # SQL では "(sortkey ~ ?) = ?" に、この順で渡す (値は 2 つともプレースホルダで渡し、SQL に埋め込まない)。
  # ページのない文字は、その文字で始まるもの。komadome-rs の sortkey_filter (export/db_helpers.rs) と同じ。
  def self.sortkey_filter(char)
    return [ANY_KANA_PATTERN, false] if char.blank? || char == 'その他'

    [sortkey_pattern(char) || "^#{Regexp.escape(char)}", true]
  end

  # 読み (sortkey) の載るページ。先頭の 1 文字だけを渡してもよい
  def self.from_kana(sortkey)
    new(ROMA2KANA.invert[of_sortkey(sortkey)] || :zz)
  end

  def self.each_sym_and_char(&)
    ROMA2KANA.each_pair(&)
  end

  def self.each_column_key(&)
    ROMA2KANA_CHARS.each_key(&)
  end

  def self.each_column_chars
    ROMA2KANA_CHARS.each_value do |value|
      yield value.chars
    end
  end

  def self.convert_sortkey(kana)
    # 全角カタカナをひらがなにする。「ヴ」は「ゔ」になり、次の tr で「う」になる
    str = kana.to_s.tr('ァ-ヴ', 'ぁ-ゔ')
    str.tr!(
      'ゔがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽぁぃぅぇぉっゃゅょゎ',
      'うかきくけこさしすせそたちつてとはひふへほはひふへほあいうえおつやゆよわ'
    )
    str.gsub!(/([あかさたなはまやらわ])ー/) { "#{Regexp.last_match(1)}あ" }
    str.gsub!(/([いきしちにひみりゐ])ー/) { "#{Regexp.last_match(1)}い" }
    str.gsub!(/([うくすつぬふむゆる])ー/) { "#{Regexp.last_match(1)}う" }
    str.gsub!(/([えけせてねへめれゑ])ー/) { "#{Regexp.last_match(1)}え" }
    str.gsub!(/([おこそとのほもよろを])ー/) { "#{Regexp.last_match(1)}お" }
    str.gsub!(/[^あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわゐゑをん]/, '')

    str
  end

  def self.from_string(roma_str)
    new(roma_str.to_sym)
  end

  def initialize(roma_sym)
    @sym = roma_sym
    raise Kana::Error, "invalid symbol (#{@sym})" unless ROMA2KANA.keys.include?(@sym)
  end

  def to_chars
    raise Kana::Error, "invalid symbol (#{@sym})" unless ROMA2KANA_CHARS.keys.include?(@sym)

    ROMA2KANA_CHARS[@sym].chars
  end

  def to_char(other: nil)
    ROMA2KANA[@sym] || other
  end

  def to_symbol_and_index
    kana_char = to_char(other: 'not_found')
    ROMA2KANA_CHARS.each_pair do |roma, kana_str|
      idx = kana_str.index(kana_char)
      return roma, idx if idx
    end
    [:zz, 0]
  end
end
