# frozen_string_literal: true

module NatsuzoraContext
  # Builds the context hash for cards/show.ntzr (図書カード).
  class CardBuilder
    def initialize(work, person_id)
      @work = work
      @person_id = person_id
    end

    def build
      main_site_url = Rails.application.config.x.main_site_url.to_s
      first_author_id = @work.first_author&.id || @person_id
      bgcolor = @work.copyright? ? 'bg-rose-50' : 'bg-sky-50'
      xhtml_workfile = @work.xhtml_link
      xhtml_url = xhtml_workfile ? workfile_download_url(xhtml_workfile, first_author_id, main_site_url) : nil
      bibclasses_text = @work.bibclasses.map do |b|
        b.note.present? ? "#{b.name}#{b.num} #{b.note}" : "#{b.name} #{b.num}"
      end.join(', ')

      {
        'page_title' => "図書カード：#{@work.title} | 青空文庫",
        'bgcolor' => bgcolor,
        'work_id' => @work.id,
        'person_id' => @person_id,
        'first_author_id' => first_author_id,
        'title' => @work.title.to_s,
        'title_kana' => @work.title_kana.to_s,
        'subtitle' => @work.subtitle.to_s,
        'subtitle_kana' => @work.subtitle_kana.to_s,
        'original_title' => @work.original_title.to_s,
        'collection' => @work.collection.to_s,
        'collection_kana' => @work.collection_kana.to_s,
        'kana_type' => @work.kana_type&.name.to_s,
        'started_on' => @work.started_on.to_s,
        # 備考のない作品 (NULL か空文字列) は、図書カードに備考の欄を出さない (komadome-rs の has_note と同じ)
        'has_note' => !@work.note.to_s.empty?,
        'note' => @work.note_without_link_tag.to_s,
        'first_appearance' => @work.first_appearance.to_s,
        'description' => nl2br(@work.description.to_s),
        'has_copyright' => @work.copyright?,
        'card_path' => "/cards/#{format('%06d', first_author_id)}/card#{@work.id}.html",
        # リンクを共有したときに出る内容 (Open Graph のタグ)。komadome-rs の og_url / og_title / og_image と同じ
        'og_url' => "#{main_site_url}/cards/#{format('%06d', first_author_id)}/card#{@work.id}.html",
        'og_title' => "#{@work.title} (#{author_names.join('　')})",
        'og_image' => "#{main_site_url}/images/top_logo_300x300.png",
        'xhtml_url' => xhtml_url,
        'read_links' => build_read_links(first_author_id, main_site_url),
        'bibclasses_text' => bibclasses_text,
        'booklog_url' => "http://booklog.jp/item/7/#{@work.id}",
        'voyger_url' => "http://aozora.binb.jp/reader/main.html?cid=#{@work.id}",
        'airzoshi_url' => "https://www.satokazzz.com/airzoshi/reader.php?action=aozora&id=#{@work.id}",
        'rodoku_url' => "https://www.google.co.jp/search?hl=ja&source=hp&q=青空文庫+朗読+#{@work.title}",
        'authors' => build_authors,
        'translators' => build_translators,
        'editors' => build_editors,
        'workfiles' => build_workfiles(first_author_id, main_site_url),
        'original_books' => build_original_books,
        'work_workers' => build_work_workers,
        'bibclasses' => build_bibclasses,
        'work_people_details' => build_work_people_details,
        'sites' => build_sites
      }
    end

    private

    def nl2br(str)
      str.gsub("\r\n", '<br>').gsub("\n", '<br>')
    end

    # 著者名。人物 ID の順 (図書カードに並べる順)
    def author_names
      @work.work_people.select { |wp| wp.role_id == 1 }.sort_by { |wp| [wp.person_id, wp.id] }.map { |wp| wp.person.name }
    end

    def build_authors
      @work.work_people.select { |wp| wp.role_id == 1 }.map do |wp|
        { 'id' => wp.person.id, 'name' => wp.person.name, 'name_kana' => wp.person.name_kana,
          'copyright_flag' => wp.person.copyright_flag }
      end
    end

    def build_translators
      @work.work_people.select { |wp| wp.role_id == 2 }.map do |wp|
        { 'id' => wp.person.id, 'name' => wp.person.name, 'name_kana' => wp.person.name_kana }
      end
    end

    def build_editors
      @work.work_people.select { |wp| wp.role_id == 3 }.map do |wp|
        { 'id' => wp.person.id, 'name' => wp.person.name, 'name_kana' => wp.person.name_kana }
      end
    end

    def build_workfiles(first_author_id, main_site_url)
      @work.workfiles.map do |file|
        download_url = workfile_download_url(file, first_author_id, main_site_url)
        {
          'id' => file.id,
          'filename' => file.filename.to_s,
          'filesize' => file.filesize,
          'filetype' => file.filetype&.name.to_s,
          'filetype_id' => file.filetype_id,
          'is_html' => file.html?,
          'compresstype' => file.compresstype&.name.to_s,
          'charset' => file.charset&.name.to_s,
          'file_encoding' => file.file_encoding&.name.to_s,
          'url' => file.url.to_s,
          'download_url' => download_url || '',
          'download_display' => download_url || '',
          'registered_on' => file.registered_on.to_s,
          'last_updated_on' => file.last_updated_on.to_s
        }
      end
    end

    # 「いますぐ…版で読む」のリンク。HTML と XHTML のファイルごとに 1 つ (komadome-rs の read_links と同じ)。
    def build_read_links(first_author_id, main_site_url)
      @work.html_workfiles.filter_map do |workfile|
        url = workfile_download_url(workfile, first_author_id, main_site_url)
        { 'label' => workfile.html_label, 'url' => url } if url
      end
    end

    def build_original_books
      @work.original_books.each_with_index.map do |ob, i|
        # 「入力に使用」「校正に使用」は底本 (booktype 1) にだけ出す (komadome-rs と同じ。親本には出さない)
        teihon = ob.booktype_id == 1
        {
          'is_first' => i == 0,
          'title' => ob.title.to_s,
          'publisher' => ob.publisher.to_s,
          'first_pubdate' => ob.first_pubdate.to_s,
          'input_edition' => teihon ? ob.input_edition.to_s : '',
          'proof_edition' => teihon ? ob.proof_edition.to_s : '',
          'booktype' => ob.booktype&.name.to_s,
          'booktype_id' => ob.booktype_id,
          # 備考は、底本にも親本にも出す。空白だけなら出さない (komadome-rs と同じ)
          'note' => ob.shown_note
        }
      end
    end

    def build_work_workers
      @work.work_workers.map do |ww|
        { 'name' => ww.worker&.name.to_s, 'role' => ww.worker_role&.name.to_s }
      end
    end

    def build_bibclasses
      @work.bibclasses.map do |b|
        { 'name' => b.name, 'num' => b.num, 'note' => b.note.to_s }
      end
    end

    def build_work_people_details
      @work.work_people.each_with_index.map do |wp, i|
        person = wp.person
        {
          'index' => i,
          'is_first' => i == 0,
          'role_name' => wp.role&.name.to_s,
          'person_id' => person.id,
          'name' => person.name,
          'name_kana' => person.name_kana,
          'name_en' => person.name_en.to_s,
          'born_on' => person.born_on.to_s,
          'died_on' => person.died_on.to_s,
          'description' => nl2br(person.description.to_s)
        }
      end
    end

    def build_sites
      @work.card_sites.map do |s|
        { 'name' => s.name.to_s, 'url' => s.url.to_s, 'note' => s.shown_note }
      end
    end

    def workfile_download_url(workfile, person_id, main_site_url)
      return workfile.url if workfile.url.present?
      return nil if workfile.filename.blank?

      "#{main_site_url}/cards/#{format('%06d', person_id)}/files/#{workfile.filename}"
    end
  end
end
