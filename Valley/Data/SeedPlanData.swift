import Foundation

// OWNER: Kynaston.
// 7-day canonical plan "I Have a New Name" in en / zh-Hans / ms / ta.
//
// NATIVE-SPEAKER REVIEW NEEDED before the pitch:
// - zh-Hans: scripture phrases follow 和合本 wording loosely; check Day 1 (称义/得荣耀),
//   Day 5 (有君尊的祭司) and Day 7 (白石/新名) read naturally.
// - ms: Malay is written in a neutral Malaysian/Singaporean register. "Tuhan" is used
//   throughout (not "Allah") — confirm the group's preference. Check Day 5 "tersepit".
// - ta: Tamil scripture quotes lean on the traditional (BSI/O.V.) style; check Day 3
//   ("நீ என்னுடையவன்"), Day 6 and Day 7 for natural phrasing.

enum SeedPlanData {
    static let canonicalPlanId = "i-have-a-new-name-7d"

    static let plan = CanonicalPlan(
        id: canonicalPlanId,
        titles: [
            .en: "I Have a New Name",
            .zhHans: "我有了新名字",
            .ms: "Aku Ada Nama Baru",
            .ta: "எனக்கு ஒரு புதிய பெயர்",
        ],
        days: [day1, day2, day3, day4, day5, day6, day7]
    )

    private static func day(_ n: Int, _ passage: PassageRef, _ v: [(AppLang, String, String)]) -> PlanDay {
        PlanDay(
            day: n,
            passage: passage,
            variants: Dictionary(uniqueKeysWithValues: v.map { ($0.0, PlanVariant(lang: $0.0, title: $0.1, devotional: $0.2)) })
        )
    }

    // MARK: Day 1 — Romans 8:28-30

    static let day1 = day(1, PassageRef(bookId: "ROM", chapter: 8, verseStart: 28, verseEnd: 30), [
        (.en, "Called According to His Purpose",
         "Before you were known by anyone else, you were known by God. Paul says that those God foreknew, He also called, justified and glorified. Your story did not begin with your mistakes or with what others call you. It began with God's purpose. Whatever today holds, at school, at work or at home, He is working all things together for good. Rest in being known by Him."),
        (.zhHans, "按祂旨意被召",
         "在任何人认识你之前，神早已认识你。保罗说，神预先所知道的人，就召他们来；所召来的人，又称他们为义；所称为义的人，又叫他们得荣耀。你的故事不是从你的过错开始，也不是从别人怎样称呼你开始，而是从神的旨意开始。无论今天在学校、职场或家里遇到什么，祂都使万事互相效力，叫爱祂的人得益处。安息在祂对你的认识里。"),
        (.ms, "Dipanggil Menurut Rencana-Nya",
         "Sebelum sesiapa pun mengenali kamu, Tuhan sudah mengenali kamu. Paulus berkata bahawa mereka yang dikenal Tuhan dari semula, Dia juga panggil, benarkan dan muliakan. Kisah hidupmu tidak bermula dengan kesilapanmu atau dengan apa yang orang lain gelarkan kamu. Ia bermula dengan rencana Tuhan. Apa pun yang berlaku hari ini, di sekolah, di tempat kerja atau di rumah, Dia sedang mendatangkan kebaikan melalui segala perkara. Berehatlah kerana kamu dikenali oleh-Nya."),
        (.ta, "அவருடைய நோக்கத்தின்படி அழைக்கப்பட்டவர்கள்",
         "வேறு யாரும் உங்களை அறிவதற்கு முன்பே, தேவன் உங்களை அறிந்திருந்தார். தேவன் முன்னறிந்தவர்களை அழைத்தார், நீதிமான்களாக்கினார், மகிமைப்படுத்தினார் என்று பவுல் சொல்கிறார். உங்கள் கதை உங்கள் தவறுகளிலிருந்தோ மற்றவர்கள் உங்களை அழைக்கும் பெயரிலிருந்தோ தொடங்கவில்லை. அது தேவனுடைய நோக்கத்திலிருந்து தொடங்கியது. இன்று பள்ளியிலோ, வேலையிலோ, வீட்டிலோ எது நடந்தாலும், அவர் எல்லாவற்றையும் நன்மைக்கேதுவாக நடத்துகிறார். அவரால் அறியப்பட்டிருப்பதில் இளைப்பாறுங்கள்."),
    ])

    // MARK: Day 2 — 2 Corinthians 5:17

    static let day2 = day(2, PassageRef(bookId: "2CO", chapter: 5, verseStart: 17, verseEnd: 17), [
        (.en, "A New Creation",
         "If anyone is in Christ, the new creation has come. The old has gone; the new is here. This is not self-improvement. It is God's work, finished in Jesus. You may still carry old habits and old labels, but they no longer define you. Today, when an old voice tells you who you are, answer it with God's word: I am a new creation."),
        (.zhHans, "新造的人",
         "若有人在基督里，他就是新造的人，旧事已过，都变成新的了。这不是自我改进，而是神在耶稣里成就的工作。你也许仍带着旧的习惯和旧的标签，但它们不再定义你。今天，当旧的声音告诉你你是谁时，就用神的话回答：我是新造的人。"),
        (.ms, "Ciptaan Baru",
         "Jika sesiapa berada di dalam Kristus, dia ialah ciptaan baru. Yang lama sudah berlalu; yang baru sudah tiba. Ini bukan usaha memperbaiki diri. Ini kerja Tuhan yang telah disempurnakan di dalam Yesus. Mungkin kamu masih membawa tabiat lama dan label lama, tetapi semua itu tidak lagi menentukan siapa kamu. Hari ini, apabila suara lama memberitahu siapa kamu, jawablah dengan firman Tuhan: aku ciptaan baru."),
        (.ta, "புதிய சிருஷ்டி",
         "ஒருவன் கிறிஸ்துவுக்குள் இருந்தால், அவன் புதிய சிருஷ்டியாயிருக்கிறான்; பழையவைகள் ஒழிந்துபோயின, எல்லாம் புதிதாயின. இது சுயமுன்னேற்றம் அல்ல; இயேசுவுக்குள் தேவன் நிறைவேற்றிய கிரியை. பழைய பழக்கங்களையும் பழைய அடையாளங்களையும் நீங்கள் இன்னும் சுமந்துகொண்டிருக்கலாம், ஆனால் அவை இனி உங்களை வரையறுப்பதில்லை. இன்று ஒரு பழைய குரல் நீங்கள் யார் என்று சொல்லும்போது, தேவனுடைய வார்த்தையால் பதில் சொல்லுங்கள்: நான் புதிய சிருஷ்டி."),
    ])

    // MARK: Day 3 — Isaiah 43:1-3

    static let day3 = day(3, PassageRef(bookId: "ISA", chapter: 43, verseStart: 1, verseEnd: 3), [
        (.en, "Called by Name",
         "“Do not fear, for I have redeemed you; I have called you by name; you are Mine.” God spoke these words to a people facing deep waters and fire. He did not promise that hard days would never come. He promised His presence in them. Hear your own name in this verse today. The One who made you walks with you through every river."),
        (.zhHans, "按名召你",
         "“不要害怕，因为我救赎了你；我曾提你的名召你，你是属我的。”神向一群面对深水与烈火的百姓说这话。祂没有应许艰难的日子永不临到，祂应许的是在其中与他们同在。今天，在这节经文里听见你自己的名字。那创造你的，必与你同行，走过每一条江河。"),
        (.ms, "Dipanggil dengan Nama",
         "“Jangan takut, kerana Aku telah menebus kamu; Aku telah memanggil kamu dengan namamu; kamu milik-Ku.” Tuhan mengucapkan kata-kata ini kepada umat yang menghadapi air yang dalam dan api. Dia tidak berjanji bahawa hari yang sukar tidak akan datang. Dia berjanji akan hadir bersama mereka di dalamnya. Dengarlah namamu sendiri dalam ayat ini hari ini. Dia yang menciptamu berjalan bersamamu melalui setiap sungai."),
        (.ta, "பேர்சொல்லி அழைத்தேன்",
         "“பயப்படாதே, நான் உன்னை மீட்டுக்கொண்டேன்; உன்னைப் பேர்சொல்லி அழைத்தேன்; நீ என்னுடையவன்.” ஆழமான தண்ணீர்களையும் நெருப்பையும் எதிர்கொண்ட ஒரு ஜனத்திடம் தேவன் இந்த வார்த்தைகளைச் சொன்னார். கடினமான நாட்கள் வராது என்று அவர் வாக்களிக்கவில்லை; அவற்றில் தம்முடைய பிரசன்னத்தை வாக்களித்தார். இன்று இந்த வசனத்தில் உங்கள் சொந்தப் பெயரைக் கேளுங்கள். உங்களை உண்டாக்கினவர் ஒவ்வொரு ஆற்றின் வழியாகவும் உங்களோடு நடக்கிறார்."),
    ])

    // MARK: Day 4 — John 1:12-13

    static let day4 = day(4, PassageRef(bookId: "JHN", chapter: 1, verseStart: 12, verseEnd: 13), [
        (.en, "Children of God",
         "To all who received Him, He gave the right to become children of God. Not by family name, not by effort, not by anyone's approval, but born of God. In a culture where our surname carries our family's honour, this is good news: you carry His name too. Today, receive again what He has given. You belong in the family of God."),
        (.zhHans, "神的儿女",
         "凡接待祂的，祂就赐他们权柄，作神的儿女。不是凭家族的姓氏，不是凭努力，也不是凭任何人的认可，乃是从神生的。在一个姓氏承载家族荣誉的文化里，这是好消息：你也带着祂的名。今天，再一次领受祂所赐的。你属于神的家。"),
        (.ms, "Anak-anak Tuhan",
         "Kepada semua yang menerima-Nya, Dia memberi hak untuk menjadi anak-anak Tuhan. Bukan kerana nama keluarga, bukan kerana usaha, bukan kerana restu sesiapa, tetapi dilahirkan daripada Tuhan. Dalam budaya di mana nama keluarga membawa maruah keluarga, ini berita baik: kamu juga membawa nama-Nya. Hari ini, terimalah sekali lagi apa yang telah Dia berikan. Kamu sebahagian daripada keluarga Tuhan."),
        (.ta, "தேவனுடைய பிள்ளைகள்",
         "அவரை ஏற்றுக்கொண்ட யாவருக்கும் தேவனுடைய பிள்ளைகளாகும்படி அவர் அதிகாரம் கொடுத்தார். குடும்பப் பெயரினாலோ, முயற்சியினாலோ, யாருடைய அங்கீகாரத்தினாலோ அல்ல, தேவனால் பிறந்தவர்கள். குடும்பப் பெயர் குடும்பத்தின் கௌரவத்தைச் சுமக்கும் கலாச்சாரத்தில், இது நற்செய்தி: நீங்களும் அவருடைய பெயரைச் சுமக்கிறீர்கள். இன்று அவர் கொடுத்ததை மீண்டும் பெற்றுக்கொள்ளுங்கள். நீங்கள் தேவனுடைய குடும்பத்தைச் சேர்ந்தவர்கள்."),
    ])

    // MARK: Day 5 — 1 Peter 2:9-10

    static let day5 = day(5, PassageRef(bookId: "1PE", chapter: 2, verseStart: 9, verseEnd: 10), [
        (.en, "A Chosen People",
         "Once you were not a people, but now you are the people of God. Peter wrote to scattered believers living far from home, often misunderstood. He reminded them that they were chosen, royal and holy, called out of darkness into His wonderful light. You may feel in between cultures or languages. In Christ, you are not in between. You are His."),
        (.zhHans, "被拣选的族类",
         "你们从前算不得子民，现在却作了神的子民。彼得写信给分散在各地、远离家乡、常被误解的信徒。他提醒他们：他们是被拣选的族类，是有君尊的祭司，是圣洁的国度，蒙召出黑暗入奇妙的光明。你也许觉得自己夹在不同的文化或语言之间。在基督里，你不是夹在中间，你是属祂的。"),
        (.ms, "Umat Pilihan",
         "Dahulu kamu bukan umat, tetapi sekarang kamu umat Tuhan. Petrus menulis kepada orang percaya yang tersebar jauh dari kampung halaman dan sering disalah faham. Dia mengingatkan mereka bahawa mereka dipilih, berdiraja dan kudus, dipanggil keluar dari kegelapan ke dalam terang-Nya yang ajaib. Mungkin kamu rasa tersepit di antara budaya atau bahasa. Di dalam Kristus, kamu tidak tersepit. Kamu milik-Nya."),
        (.ta, "தெரிந்துகொள்ளப்பட்ட சந்ததி",
         "முன்னே நீங்கள் ஜனங்களாயிருக்கவில்லை, இப்பொழுதோ தேவனுடைய ஜனங்களாயிருக்கிறீர்கள். வீட்டைவிட்டுத் தூரத்தில் சிதறி வாழ்ந்து, அடிக்கடி தவறாகப் புரிந்துகொள்ளப்பட்ட விசுவாசிகளுக்குப் பேதுரு எழுதினார். அவர்கள் தெரிந்துகொள்ளப்பட்டவர்கள், ராஜரீகமானவர்கள், பரிசுத்தமானவர்கள், இருளிலிருந்து அவருடைய ஆச்சரியமான ஒளிக்குள் அழைக்கப்பட்டவர்கள் என்று நினைப்பூட்டினார். கலாச்சாரங்களுக்கோ மொழிகளுக்கோ இடையில் சிக்கியிருப்பதாக நீங்கள் உணரலாம். கிறிஸ்துவுக்குள் நீங்கள் இடையில் இல்லை. நீங்கள் அவருடையவர்கள்."),
    ])

    // MARK: Day 6 — Ephesians 2:10

    static let day6 = day(6, PassageRef(bookId: "EPH", chapter: 2, verseStart: 10, verseEnd: 10), [
        (.en, "His Workmanship",
         "We are God's handiwork, created in Christ Jesus to do good works, which He prepared in advance for us to do. You are not an accident or a project left half done. You are a work of the Master's hands. The good works ahead are not a test to earn His love. They are a path He has already prepared. Walk in it today."),
        (.zhHans, "祂的工作",
         "我们原是神的工作，在基督耶稣里造成的，为要叫我们行善，就是神所预备叫我们行的。你不是一个意外，也不是一件半途而废的作品。你是主手中的杰作。前面的善行不是为了赢得祂的爱而设的考试，而是祂早已预备好的道路。今天就行在其中。"),
        (.ms, "Hasil Kerja Tangan-Nya",
         "Kita ialah hasil kerja tangan Tuhan, diciptakan di dalam Kristus Yesus untuk melakukan perbuatan baik yang telah Dia sediakan terlebih dahulu. Kamu bukan kebetulan atau projek yang ditinggalkan separuh jalan. Kamu ialah karya tangan Tuhan. Perbuatan baik di hadapanmu bukan ujian untuk mendapatkan kasih-Nya. Ia jalan yang telah Dia sediakan. Berjalanlah di dalamnya hari ini."),
        (.ta, "அவருடைய செய்கை",
         "நாம் தேவனுடைய செய்கையாயிருக்கிறோம்; நற்கிரியைகளைச் செய்கிறதற்கு கிறிஸ்து இயேசுவுக்குள் சிருஷ்டிக்கப்பட்டோம்; அவைகளில் நாம் நடக்கும்படி அவைகளைத் தேவன் முன்னதாக ஆயத்தம்பண்ணியிருக்கிறார். நீங்கள் ஒரு தற்செயல் அல்ல, பாதியில் விடப்பட்ட வேலையும் அல்ல. நீங்கள் எஜமானுடைய கரங்களின் படைப்பு. முன்னிருக்கும் நற்கிரியைகள் அவருடைய அன்பைச் சம்பாதிக்கும் சோதனை அல்ல; அவர் ஏற்கனவே ஆயத்தம்பண்ணிய பாதை. இன்று அதில் நடவுங்கள்."),
    ])

    // MARK: Day 7 — Revelation 2:17

    static let day7 = day(7, PassageRef(bookId: "REV", chapter: 2, verseStart: 17, verseEnd: 17), [
        (.en, "A New Name",
         "To the one who overcomes, Jesus promises a white stone with a new name written on it, known only to the one who receives it. Some names were given to you by others, and some you gave yourself. But the final word on who you are belongs to Jesus. He knows you completely. As this plan ends, thank Him for the new name He gives."),
        (.zhHans, "新名",
         "得胜的，耶稣应许赐他一块白石，上面写着新名，除了那领受的以外，没有人能认识。有些名字是别人给你的，有些是你给自己的。但关于你是谁，最后的定论属于耶稣。祂完全认识你。在这个读经计划结束时，为祂所赐的新名感谢祂。"),
        (.ms, "Nama Baru",
         "Kepada yang menang, Yesus menjanjikan sebutir batu putih dengan nama baru tertulis padanya, yang hanya diketahui oleh orang yang menerimanya. Ada nama yang diberikan oleh orang lain, dan ada yang kamu berikan kepada diri sendiri. Tetapi kata terakhir tentang siapa kamu milik Yesus. Dia mengenalimu sepenuhnya. Ketika rancangan ini berakhir, bersyukurlah kepada-Nya atas nama baru yang Dia berikan."),
        (.ta, "புதிய நாமம்",
         "ஜெயங்கொள்ளுகிறவனுக்கு, அதைப் பெறுகிறவனேயன்றி வேறொருவனும் அறியாத புதிய நாமம் எழுதப்பட்ட வெண்மையான குறிக்கல்லைக் கொடுப்பேன் என்று இயேசு வாக்களிக்கிறார். சில பெயர்களை மற்றவர்கள் உங்களுக்குக் கொடுத்தார்கள், சிலவற்றை நீங்களே உங்களுக்குக் கொடுத்துக்கொண்டீர்கள். ஆனால் நீங்கள் யார் என்பதைப் பற்றிய இறுதி வார்த்தை இயேசுவுடையது. அவர் உங்களை முழுமையாக அறிந்திருக்கிறார். இந்தத் திட்டம் முடியும்போது, அவர் தரும் புதிய நாமத்திற்காக அவருக்கு நன்றி சொல்லுங்கள்."),
    ])

    // MARK: Offline demo group (used when Supabase isn't configured)

    static let demoMembers: [GroupMember] = [
        GroupMember(id: SeedIDs.sarah, groupId: SeedIDs.group, name: "Sarah", primaryLang: .en, heartLang: nil, country: "SG"),
        GroupMember(id: SeedIDs.wei, groupId: SeedIDs.group, name: "Wei", primaryLang: .en, heartLang: .zhHans, country: "SG"),
        GroupMember(id: SeedIDs.ahMa, groupId: SeedIDs.group, name: "Ah Ma", primaryLang: .zhHans, heartLang: nil, country: "SG"),
    ]

    /// Everyone you can invite, mirroring supabase/migrations/20261129100000_groups_and_friends.sql.
    static let demoFriends: [Friend] = demoMembers.map {
        Friend(id: $0.id, name: $0.name, primaryLang: $0.primaryLang, heartLang: $0.heartLang, country: $0.country)
    } + [
        Friend(id: UUID(uuidString: "f1000000-0000-0000-0000-000000000001")!, name: "Aisyah", primaryLang: .ms, heartLang: nil, country: "MY"),
        Friend(id: UUID(uuidString: "f1000000-0000-0000-0000-000000000002")!, name: "Priya", primaryLang: .ta, heartLang: .en, country: "IN"),
        Friend(id: UUID(uuidString: "f1000000-0000-0000-0000-000000000003")!, name: "Joshua", primaryLang: .en, heartLang: nil, country: "PH"),
        Friend(id: UUID(uuidString: "f1000000-0000-0000-0000-000000000004")!, name: "Li Na", primaryLang: .zhHans, heartLang: nil, country: "CN"),
        Friend(id: UUID(uuidString: "f1000000-0000-0000-0000-000000000005")!, name: "Kavitha", primaryLang: .ta, heartLang: nil, country: "LK"),
        Friend(id: UUID(uuidString: "f1000000-0000-0000-0000-000000000006")!, name: "Daniel", primaryLang: .en, heartLang: .zhHans, country: "MY"),
        Friend(id: UUID(uuidString: "f1000000-0000-0000-0000-000000000007")!, name: "Hannah", primaryLang: .en, heartLang: nil, country: "AU"),
        Friend(id: UUID(uuidString: "f1000000-0000-0000-0000-000000000008")!, name: "Nurul", primaryLang: .ms, heartLang: .en, country: "BN"),
    ]

    static let demoGroup = GroupSummary(id: SeedIDs.group, name: "Tan Family Cell Group",
                                        canonicalPlanId: canonicalPlanId, createdBy: SeedIDs.wei,
                                        memberCount: demoMembers.count)

    static let demoComments: [GroupComment] = [
        GroupComment(
            id: UUID(uuidString: "cccccccc-0000-0000-0000-000000000001")!,
            groupId: SeedIDs.group, day: 1, verseRef: "ROM 8:28", authorId: SeedIDs.sarah, lang: .en,
            text: "Needed this today. Work has been a lot, but He is working all things together.",
            translations: ["zh-Hans": "今天正需要这句话。工作很忙，但祂正在使万事互相效力。"],
            createdAt: .now.addingTimeInterval(-3600)
        ),
        GroupComment(
            id: UUID(uuidString: "cccccccc-0000-0000-0000-000000000002")!,
            groupId: SeedIDs.group, day: 1, verseRef: "ROM 8:28", authorId: SeedIDs.wei, lang: .zhHans,
            text: "祂早就认识我们，这让我很安心。",
            translations: ["en": "He knew us long before — that gives me real peace."],
            createdAt: .now.addingTimeInterval(-1800)
        ),
        GroupComment(
            id: UUID(uuidString: "cccccccc-0000-0000-0000-000000000101")!,
            groupId: SeedIDs.group, planId: MeetJesusPlanData.canonicalPlanId, day: 1, verseRef: "MRK 10:14",
            authorId: SeedIDs.ahMa, lang: .zhHans,
            text: "耶稣把孩子抱在怀里。就像我抱孙子一样，祂也这样抱着我们。",
            translations: ["en": "Jesus took the children in His arms. The way I hold my grandchildren, He holds us."],
            createdAt: .now.addingTimeInterval(-1200)
        ),
    ]
}
