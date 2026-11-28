import Foundation

// 30-day plan "Meet Jesus", adapted from the YouVersion plan by The Chosen
// (https://www.bible.com/reading-plans/77730). We reuse the outline only (day titles and
// scripture readings), credited in the app. The devotional text in this file is original
// to Valley/BridgeWord and does NOT copy The Chosen's devotionals. Keep it that way: the
// original devotional text is copyrighted.
//
// NATIVE-SPEAKER REVIEW NEEDED (same caveats as SeedPlanData):
// - zh-Hans: scripture phrases loosely follow 和合本.
// - ms: neutral Malaysian/Singaporean register, "Tuhan" throughout.
// - ta: scripture phrasing leans on the traditional O.V. style.

enum MeetJesusPlanData {
    static let canonicalPlanId = "meet-jesus-30d"

    static let plan = CanonicalPlan(
        id: canonicalPlanId,
        titles: [
            .en: "Meet Jesus",
            .zhHans: "认识耶稣",
            .ms: "Kenali Yesus",
            .ta: "இயேசுவைச் சந்தியுங்கள்",
        ],
        days: days,
        source: PlanSource(
            publisher: "The Chosen",
            publisherURL: URL(string: "https://watch.thechosen.tv")!,
            youVersionURL: URL(string: "https://www.bible.com/reading-plans/77730")!
        )
    )

    private static func p(_ book: String, _ chapter: Int, _ start: Int, _ end: Int? = nil) -> PassageRef {
        PassageRef(bookId: book, chapter: chapter, verseStart: start, verseEnd: end ?? start)
    }

    private static func day(_ n: Int, _ passage: PassageRef, also: [PassageRef] = [],
                            _ v: [(AppLang, String, String)]) -> PlanDay {
        PlanDay(
            day: n,
            passage: passage,
            variants: Dictionary(uniqueKeysWithValues: v.map { ($0.0, PlanVariant(lang: $0.0, title: $0.1, devotional: $0.2)) }),
            alsoRead: also
        )
    }

    static let days: [PlanDay] = [
        // MARK: Week 1 — Who is He?

        day(1, p("MRK", 10, 13, 16), also: [p("JHN", 1, 14)], [
            (.en, "What Is Jesus Really Like?",
             "When parents brought their children, the disciples tried to send them away, but Jesus was indignant and took the children into His arms. The Word became flesh and lived among us. God did not stay far off. Whatever picture of Jesus you grew up with, start this plan by letting Him be as near to you as He was to those children."),
            (.zhHans, "耶稣到底是怎样的？",
             "父母带小孩来见耶稣，门徒却要打发他们走；耶稣看见就恼怒，把孩子抱在怀里。道成了肉身，住在我们中间，神没有远远站着。无论你从小对耶稣有怎样的印象，在这个计划的开始，让祂像亲近那些孩子一样亲近你。"),
            (.ms, "Bagaimanakah Yesus Sebenarnya?",
             "Apabila ibu bapa membawa anak-anak mereka, murid-murid cuba menghalau mereka, tetapi Yesus marah lalu memeluk kanak-kanak itu. Firman telah menjadi manusia dan tinggal di antara kita. Tuhan tidak berdiri jauh. Apa pun gambaran tentang Yesus yang kamu bawa sejak kecil, mulakan rancangan ini dengan membiarkan Dia sedekat itu denganmu."),
            (.ta, "இயேசு உண்மையில் எப்படிப்பட்டவர்?",
             "பெற்றோர் தங்கள் பிள்ளைகளைக் கொண்டுவந்தபோது சீஷர்கள் அவர்களைத் தடுத்தார்கள்; ஆனால் இயேசு கோபமடைந்து, பிள்ளைகளை அணைத்துக்கொண்டார். வார்த்தை மாம்சமாகி நம்மிடையே வாசம்பண்ணினார்; தேவன் தூரத்தில் நிற்கவில்லை. சிறுவயதிலிருந்து இயேசுவைப் பற்றி உங்களுக்கு எந்தச் சித்திரம் இருந்தாலும், அந்தப் பிள்ளைகளுக்கு அருகில் இருந்ததுபோல அவர் உங்களுக்கும் அருகில் இருக்கட்டும்."),
        ]),

        day(2, p("MAT", 11, 28, 30), [
            (.en, "Come to Me",
             "Jesus does not say, “Get yourself together, then come.” He says, “Come to Me, all who are weary.” His yoke is easy because He carries the weight with you. Name the one thing you are most tired of carrying, and bring it to Him today."),
            (.zhHans, "到我这里来",
             "耶稣没有说：“先把自己整理好，再来。”祂说：“凡劳苦担重担的人，可以到我这里来。”祂的轭是容易的，因为祂与你同负重担。说出你最疲于背负的一件事，今天就把它带到祂面前。"),
            (.ms, "Marilah kepada-Ku",
             "Yesus tidak berkata, “Betulkan dirimu dahulu, kemudian datang.” Dia berkata, “Marilah kepada-Ku, semua yang letih lesu.” Kuk-Nya mudah kerana Dia memikul beban itu bersamamu. Namakan satu perkara yang paling meletihkan untuk kamu pikul, dan bawalah kepada-Nya hari ini."),
            (.ta, "என்னிடத்தில் வாருங்கள்",
             "“முதலில் உன்னைச் சரிசெய்துகொண்டு வா” என்று இயேசு சொல்லவில்லை. “வருத்தப்பட்டுப் பாரஞ்சுமக்கிறவர்களே, என்னிடத்தில் வாருங்கள்” என்கிறார். அவருடைய நுகம் மெதுவானது, ஏனெனில் அவர் உங்களோடு சேர்ந்து அந்தப் பாரத்தைச் சுமக்கிறார். நீங்கள் சுமந்து களைத்துப்போன ஒரு காரியத்தைப் பெயரிட்டு, இன்று அதை அவரிடம் கொண்டுவாருங்கள்."),
        ]),

        day(3, p("JHN", 2, 13, 17), [
            (.en, "The Anger of Love",
             "The same Jesus who welcomed children overturned tables in the temple. The court meant for the nations to pray had become a market, and people were being kept from God. His anger was love protecting the way to the Father. Ask Him what in your life crowds out room to pray."),
            (.zhHans, "爱中的怒气",
             "那位欢迎小孩的耶稣，也在圣殿里推翻了桌子。原本给万民祷告的院子成了市场，人被拦阻不能亲近神。祂的怒气是爱，为要守护通往父的道路。求祂指出你生活中有什么挤掉了祷告的空间。"),
            (.ms, "Kemarahan Kasih",
             "Yesus yang sama yang menyambut kanak-kanak telah menterbalikkan meja di bait suci. Halaman yang sepatutnya untuk bangsa-bangsa berdoa sudah menjadi pasar, dan orang dihalang daripada mendekati Tuhan. Kemarahan-Nya ialah kasih yang melindungi jalan kepada Bapa. Tanyalah Dia apa dalam hidupmu yang menyesakkan ruang untuk berdoa."),
            (.ta, "அன்பின் கோபம்",
             "பிள்ளைகளை வரவேற்ற அதே இயேசு, தேவாலயத்தில் மேஜைகளைக் கவிழ்த்துப்போட்டார். ஜாதிகள் ஜெபிப்பதற்கான முற்றம் சந்தையாக மாறியிருந்தது; ஜனங்கள் தேவனிடம் சேர முடியாமல் தடுக்கப்பட்டார்கள். அவருடைய கோபம், பிதாவினிடத்திற்குச் செல்லும் வழியைக் காக்கும் அன்பு. உங்கள் வாழ்க்கையில் ஜெபத்திற்கான இடத்தை எது நெருக்குகிறது என்று அவரிடம் கேளுங்கள்."),
        ]),

        day(4, p("JHN", 1, 14), [
            (.en, "Grace and Truth",
             "John says Jesus came full of grace and truth, not half of each. Grace without truth leaves us where we are; truth without grace crushes us. In Jesus you are told the truth about yourself and loved in the same breath. Which of the two do you find harder to receive from Him today?"),
            (.zhHans, "恩典与真理",
             "约翰说耶稣充充满满地有恩典有真理，不是各占一半。没有真理的恩典让我们停在原地，没有恩典的真理会把我们压垮。在耶稣里，你听见关于自己的真相，同时也被深深爱着。今天，哪一样是你比较难从祂那里领受的？"),
            (.ms, "Kasih Kurnia dan Kebenaran",
             "Yohanes berkata Yesus datang penuh dengan kasih kurnia dan kebenaran, bukan separuh setiap satu. Kasih kurnia tanpa kebenaran membiarkan kita di tempat yang sama; kebenaran tanpa kasih kurnia menghancurkan kita. Di dalam Yesus, kamu diberitahu kebenaran tentang dirimu dan dikasihi pada masa yang sama. Yang mana lebih sukar untuk kamu terima daripada-Nya hari ini?"),
            (.ta, "கிருபையும் சத்தியமும்",
             "இயேசு கிருபையினாலும் சத்தியத்தினாலும் நிறைந்தவராக வந்தார் என்று யோவான் சொல்கிறார்; ஒவ்வொன்றிலும் பாதி அல்ல. சத்தியமில்லாத கிருபை நம்மை இருந்த இடத்திலேயே விட்டுவிடும்; கிருபையில்லாத சத்தியம் நம்மை நொறுக்கிவிடும். இயேசுவுக்குள் உங்களைப் பற்றிய உண்மை சொல்லப்படுகிறது, அதே நேரத்தில் நீங்கள் நேசிக்கப்படுகிறீர்கள். இன்று இவற்றில் எதை அவரிடமிருந்து பெற்றுக்கொள்வது உங்களுக்குக் கடினமாக இருக்கிறது?"),
        ]),

        day(5, p("MAT", 11, 28, 30), also: [p("JHN", 1, 14)], [
            (.en, "The Savior You've Been Longing For",
             "Gentle and humble in heart, yet full of glory. Jesus is tender enough to approach and holy enough to trust. Many of us have looked for rest in people, success or busyness. Look back on these first days and tell Him honestly where you have been looking."),
            (.zhHans, "你一直渴慕的救主",
             "心里柔和谦卑，却又满有荣光。耶稣温柔到让人敢亲近，圣洁到值得人信靠。我们许多人曾在人、成就或忙碌中寻找安息。回顾这几天，诚实地告诉祂，你一直在哪里寻找。"),
            (.ms, "Juruselamat yang Kamu Rindukan",
             "Lemah lembut dan rendah hati, namun penuh kemuliaan. Yesus cukup lembut untuk didekati dan cukup kudus untuk dipercayai. Ramai antara kita mencari rehat dalam manusia, kejayaan atau kesibukan. Imbas kembali hari-hari pertama ini dan beritahu Dia dengan jujur di mana kamu selama ini mencari."),
            (.ta, "நீங்கள் ஏங்கிய இரட்சகர்",
             "சாந்தமும் மனத்தாழ்மையுமுள்ளவர், ஆனாலும் மகிமையால் நிறைந்தவர். அணுகும்படி மென்மையானவர், நம்பும்படி பரிசுத்தமானவர் இயேசு. நம்மில் பலர் மனிதர்களிலும், வெற்றியிலும், பரபரப்பிலும் இளைப்பாறுதலைத் தேடியிருக்கிறோம். இந்த முதல் நாட்களைத் திரும்பிப் பார்த்து, நீங்கள் எங்கே தேடிக்கொண்டிருந்தீர்கள் என்று அவரிடம் உண்மையாகச் சொல்லுங்கள்."),
        ]),

        // MARK: The Shepherd

        day(6, p("LUK", 15, 3, 7), also: [p("PSA", 23, 1), p("JHN", 10, 14)], [
            (.en, "In the Fold",
             "A shepherd with ninety-nine sheep still counts to one hundred. In Jesus' story the one is not a statistic; it is carried home on the shepherd's shoulders with joy. “I know My sheep and My sheep know Me.” You are known by name in His flock."),
            (.zhHans, "在羊圈里",
             "有九十九只羊的牧人，还是数到第一百只。在耶稣的比喻里，那一只不是一个数字；牧人欢欢喜喜地把它扛在肩上带回家。“我认识我的羊，我的羊也认识我。”在祂的羊群里，你是被叫得出名字的。"),
            (.ms, "Di Dalam Kandang",
             "Gembala yang mempunyai sembilan puluh sembilan ekor domba tetap mengira sampai seratus. Dalam kisah Yesus, yang seekor itu bukan sekadar angka; ia dipikul pulang di atas bahu gembala dengan sukacita. “Aku mengenal domba-domba-Ku dan domba-domba-Ku mengenal Aku.” Kamu dikenali dengan nama dalam kawanan-Nya."),
            (.ta, "மந்தையில்",
             "தொண்ணூற்றொன்பது ஆடுகளை வைத்திருக்கும் மேய்ப்பனும் நூறு வரை எண்ணுகிறான். இயேசுவின் உவமையில், அந்த ஒரு ஆடு வெறும் எண் அல்ல; அது சந்தோஷத்தோடு மேய்ப்பனின் தோள்களில் வீட்டிற்குச் சுமந்துவரப்படுகிறது. “நான் என் ஆடுகளை அறிந்திருக்கிறேன், என் ஆடுகள் என்னை அறிந்திருக்கின்றன.” அவருடைய மந்தையில் நீங்கள் பெயர் சொல்லி அறியப்பட்டவர்கள்."),
        ]),

        day(7, p("MAT", 18, 12, 14), also: [p("ISA", 53, 6), p("2TI", 2, 13)], [
            (.en, "Out of the Fold",
             "Sheep rarely run away; they nibble their way off, one patch of grass at a time. Drifting from God usually looks like that too. But even when we are faithless, He remains faithful. If you notice distance today, that noticing is already Him calling you."),
            (.zhHans, "离开羊圈",
             "羊很少是一下子跑掉的，它们是一口一口吃着草，慢慢走远。离开神往往也是这样。但我们纵然失信，祂仍是可信的。如果你今天察觉到与神有了距离，这份察觉本身就是祂在呼唤你。"),
            (.ms, "Keluar dari Kandang",
             "Domba jarang lari; ia meragut sedikit demi sedikit sehingga jauh. Hanyut daripada Tuhan biasanya juga begitu. Tetapi walaupun kita tidak setia, Dia tetap setia. Jika kamu sedar ada jarak hari ini, kesedaran itu sendiri ialah Dia sedang memanggilmu."),
            (.ta, "மந்தைக்கு வெளியே",
             "ஆடுகள் அரிதாகவே ஓடிப்போகின்றன; ஒவ்வொரு புல்வெளியாக மேய்ந்து மெல்ல விலகிச் செல்கின்றன. தேவனைவிட்டு விலகுவதும் பெரும்பாலும் அப்படித்தான். ஆனால் நாம் உண்மையில்லாதவர்களானாலும், அவர் உண்மையுள்ளவராயிருக்கிறார். இன்று ஒரு இடைவெளியை நீங்கள் உணர்ந்தால், அந்த உணர்வே அவர் உங்களை அழைப்பதுதான்."),
        ]),

        day(8, p("LUK", 19, 10), also: [p("PSA", 34, 18)], [
            (.en, "Wandering… and Wondering Where God Is",
             "Jesus came to seek and to save the lost. The seeking comes first, and it is His. Your questions about where God is do not push Him further away. The Lord is close to the brokenhearted. Bring Him the honest question you have been afraid to ask."),
            (.zhHans, "迷失……又在想神在哪里",
             "耶稣来，为要寻找拯救失丧的人，是祂先寻找。你对“神在哪里”的疑问，不会把祂推得更远。耶和华靠近伤心的人。把你一直不敢问的真实问题带到祂面前。"),
            (.ms, "Tersesat… dan Tertanya-tanya di Mana Tuhan",
             "Yesus datang untuk mencari dan menyelamatkan yang hilang. Dia yang mencari dahulu. Soalanmu tentang di mana Tuhan tidak menolak Dia lebih jauh. Tuhan dekat kepada orang yang patah hati. Bawalah kepada-Nya soalan jujur yang selama ini kamu takut untuk tanya."),
            (.ta, "வழிதவறி… தேவன் எங்கே என்று யோசிக்கும்போது",
             "இழந்துபோனதைத் தேடவும் இரட்சிக்கவுமே இயேசு வந்தார்; தேடுவது முதலில் அவர்தான். தேவன் எங்கே என்ற உங்கள் கேள்விகள் அவரைத் தூரத் தள்ளுவதில்லை. நொறுங்குண்ட இருதயமுள்ளவர்களுக்குக் கர்த்தர் சமீபமாயிருக்கிறார். கேட்கப் பயந்த அந்த உண்மையான கேள்வியை அவரிடம் கொண்டுவாருங்கள்."),
        ]),

        day(9, p("MAL", 3, 7), also: [p("MAT", 11, 28)], [
            (.en, "Courage to Come Back",
             "“Return to Me, and I will return to you.” Shame says you have to earn your way back first. God says the road home starts with simply turning around. You do not need a speech, only a step. What would one small step back toward Him look like today?"),
            (.zhHans, "回转的勇气",
             "“你们要转向我，我就转向你们。”羞耻感说你得先赚回资格才能回来；神说回家的路，从转身开始。你不需要准备一篇演讲，只需要踏出一步。今天，向祂回转的一小步会是什么？"),
            (.ms, "Berani untuk Kembali",
             "“Kembalilah kepada-Ku, maka Aku akan kembali kepadamu.” Rasa malu berkata kamu mesti layak dahulu sebelum kembali. Tuhan berkata jalan pulang bermula dengan berpaling sahaja. Kamu tidak perlukan ucapan, hanya satu langkah. Apakah satu langkah kecil kembali kepada-Nya hari ini?"),
            (.ta, "திரும்பி வர தைரியம்",
             "“என்னிடத்திற்குத் திரும்புங்கள், அப்பொழுது நான் உங்களிடத்திற்குத் திரும்புவேன்.” முதலில் தகுதி சம்பாதித்துவிட்டுத்தான் திரும்ப வேண்டும் என்று வெட்கம் சொல்லுகிறது. வீட்டிற்குத் திரும்பும் பாதை வெறுமனே திரும்புவதில் தொடங்குகிறது என்று தேவன் சொல்லுகிறார். உங்களுக்கு ஒரு பேச்சு தேவையில்லை, ஒரு அடி போதும். இன்று அவரை நோக்கி ஒரு சிறிய அடி எப்படி இருக்கும்?"),
        ]),

        day(10, p("LUK", 15, 6), also: [p("ZEP", 3, 17), p("ROM", 8, 1), p("EPH", 2, 8, 9)], [
            (.en, "The Shepherd's Welcome",
             "When the shepherd finds the sheep, he does not lecture it. He calls his friends and says, “Rejoice with me.” God rejoices over you with singing, and there is no condemnation for those in Christ Jesus. You were saved by grace, so you cannot lose it by failing. Receive His welcome today."),
            (.zhHans, "牧人的欢迎",
             "牧人找到羊，没有责备它，而是叫朋友来说：“和我一同欢喜吧！”神因你欢呼喜乐，在基督耶稣里的就不定罪了。你得救是本乎恩，所以不会因失败而失去。今天，领受祂的欢迎。"),
            (.ms, "Sambutan Gembala",
             "Apabila gembala menemui dombanya, dia tidak memarahinya. Dia memanggil kawan-kawannya dan berkata, “Bersukacitalah bersamaku.” Tuhan bersukacita atasmu dengan nyanyian, dan tiada penghukuman bagi mereka yang berada di dalam Kristus Yesus. Kamu diselamatkan oleh kasih kurnia, jadi kamu tidak akan kehilangannya kerana gagal. Terimalah sambutan-Nya hari ini."),
            (.ta, "மேய்ப்பனின் வரவேற்பு",
             "மேய்ப்பன் ஆட்டைக் கண்டுபிடித்தபோது அதைக் கடிந்துகொள்ளவில்லை. தன் சிநேகிதரை அழைத்து, “என்னோடுகூடச் சந்தோஷப்படுங்கள்” என்றான். தேவன் உங்கள்மேல் கெம்பீரமாய்க் களிகூருகிறார்; கிறிஸ்து இயேசுவுக்குள் இருக்கிறவர்களுக்கு ஆக்கினைத்தீர்ப்பில்லை. கிருபையினாலே இரட்சிக்கப்பட்டீர்கள், ஆகவே தோல்வியினால் அதை இழக்க முடியாது. இன்று அவருடைய வரவேற்பைப் பெற்றுக்கொள்ளுங்கள்."),
        ]),

        // MARK: The Healer

        day(11, p("MRK", 2, 1, 12), also: [p("ISA", 53, 4, 5)], [
            (.en, "Walking Wounded",
             "Four friends dug through a roof to bring a paralysed man to Jesus. Jesus saw their faith, and before healing his legs He said, “Your sins are forgiven.” He sees the wound under the wound. Who are the friends carrying you, and who could you carry to Him?"),
            (.zhHans, "带伤而行",
             "四个朋友拆了屋顶，把一个瘫子缒到耶稣面前。耶稣看见他们的信心，在医治他的腿之前，先说：“你的罪赦了。”祂看见伤口底下的伤口。谁是抬着你的朋友？你又可以把谁带到祂面前？"),
            (.ms, "Berjalan dalam Luka",
             "Empat sahabat membongkar bumbung untuk membawa seorang lumpuh kepada Yesus. Yesus melihat iman mereka, dan sebelum menyembuhkan kakinya, Dia berkata, “Dosamu sudah diampuni.” Dia melihat luka di sebalik luka. Siapakah sahabat yang mengusung kamu, dan siapa yang boleh kamu bawa kepada-Nya?"),
            (.ta, "காயங்களோடு நடப்பவர்கள்",
             "நான்கு நண்பர்கள் கூரையைப் பிரித்து, ஒரு திமிர்வாதக்காரனை இயேசுவிடம் இறக்கினார்கள். இயேசு அவர்கள் விசுவாசத்தைக் கண்டு, அவன் கால்களைக் குணமாக்குவதற்கு முன்பே, “உன் பாவங்கள் உனக்கு மன்னிக்கப்பட்டது” என்றார். காயத்திற்குக் கீழே இருக்கும் காயத்தை அவர் காண்கிறார். உங்களைச் சுமந்துவரும் நண்பர்கள் யார்? நீங்கள் யாரை அவரிடம் சுமந்துவர முடியும்?"),
        ]),

        day(12, p("JHN", 5, 1, 15), [
            (.en, "“Do You Want to Get Well?”",
             "The man by the pool had been ill for thirty-eight years. Jesus asked a question that sounds strange: “Do you want to get well?” Sometimes we have lived with a hurt so long that hope feels risky. Let Jesus ask you that question today, and answer Him honestly."),
            (.zhHans, "“你要痊愈吗？”",
             "池边那人已经病了三十八年。耶稣问了一个听来奇怪的问题：“你要痊愈吗？”有时候，我们与伤痛共处太久，以致盼望都显得冒险。今天让耶稣问你这个问题，并诚实地回答祂。"),
            (.ms, "“Mahukah Kamu Sembuh?”",
             "Lelaki di tepi kolam itu sudah sakit selama tiga puluh lapan tahun. Yesus bertanya soalan yang kedengaran pelik: “Mahukah kamu sembuh?” Kadang-kadang kita sudah hidup dengan luka begitu lama sehingga berharap terasa berisiko. Biarlah Yesus bertanya soalan itu kepadamu hari ini, dan jawablah Dia dengan jujur."),
            (.ta, "“சொஸ்தமாக விரும்புகிறாயா?”",
             "குளத்தருகே இருந்த அந்த மனுஷன் முப்பத்தெட்டு வருஷமாய் வியாதியாயிருந்தான். இயேசு விசித்திரமாகத் தோன்றும் ஒரு கேள்வியைக் கேட்டார்: “சொஸ்தமாக விரும்புகிறாயா?” சில நேரங்களில் ஒரு காயத்தோடு நீண்டகாலம் வாழ்ந்ததால், நம்பிக்கை வைப்பதே ஆபத்தாகத் தோன்றும். இன்று இயேசு அந்தக் கேள்வியை உங்களிடம் கேட்கட்டும்; அவருக்கு உண்மையாகப் பதில் சொல்லுங்கள்."),
        ]),

        day(13, p("PSA", 147, 3), [
            (.en, "Hope in the Hurting",
             "He heals the brokenhearted and binds up their wounds. The same God who counts the stars bends low to bandage hearts. Healing is not always instant, but it is never forgotten. Bring Him the hurt nobody else can see."),
            (.zhHans, "伤痛中的盼望",
             "祂医好伤心的人，裹好他们的伤处。那数点星宿的神，也俯身为破碎的心包扎。医治未必立刻发生，但从不被遗忘。把别人看不见的伤痛带到祂面前。"),
            (.ms, "Harapan dalam Kesakitan",
             "Dia menyembuhkan orang yang patah hati dan membalut luka mereka. Tuhan yang sama yang menghitung bintang-bintang membongkok untuk membalut hati. Penyembuhan tidak selalu segera, tetapi tidak pernah dilupakan. Bawalah kepada-Nya kesakitan yang tidak dapat dilihat oleh orang lain."),
            (.ta, "வேதனையில் நம்பிக்கை",
             "இருதயம் நொறுங்குண்டவர்களை அவர் குணமாக்கி, அவர்கள் காயங்களைக் கட்டுகிறார். நட்சத்திரங்களை எண்ணுகிற அதே தேவன், இருதயங்களுக்குக் கட்டுப்போடக் குனிகிறார். குணமாகுதல் எப்போதும் உடனே நடப்பதில்லை, ஆனால் அது ஒருபோதும் மறக்கப்படுவதில்லை. வேறு யாரும் காண முடியாத வேதனையை அவரிடம் கொண்டுவாருங்கள்."),
        ]),

        day(14, p("JER", 30, 17), also: [p("1PE", 5, 10)], [
            (.en, "A Savior Who Restores",
             "“I will restore you to health and heal your wounds,” God promised people others called outcasts. After you have suffered a little while, He Himself will restore, confirm and strengthen you. Restoration often begins inside, with dignity, forgiveness and hope, before circumstances change. Where do you need Him to restore you?"),
            (.zhHans, "使人复原的救主",
             "“我必使你痊愈，医好你的伤”，神向那些被别人称为被弃的人如此应许。你们暂受苦难之后，祂必亲自成全你们，坚固你们，赐力量给你们。复原常常从里面开始：尊严、饶恕、盼望，然后外在环境才改变。你需要祂在哪里使你复原？"),
            (.ms, "Juruselamat yang Memulihkan",
             "“Aku akan memulihkan kesihatanmu dan menyembuhkan lukamu,” Tuhan berjanji kepada mereka yang digelar orang buangan. Setelah kamu menderita seketika, Dia sendiri akan memulihkan, meneguhkan dan menguatkan kamu. Pemulihan sering bermula di dalam, dengan maruah, pengampunan dan harapan, sebelum keadaan berubah. Di manakah kamu perlukan Dia memulihkanmu?"),
            (.ta, "மீட்டெடுக்கும் இரட்சகர்",
             "“உனக்குச் சொஸ்தம் வரப்பண்ணி, உன் காயங்களை ஆற்றுவேன்” என்று, மற்றவர்கள் தள்ளுண்டவர்கள் என்று அழைத்த ஜனத்திற்குத் தேவன் வாக்களித்தார். நீங்கள் கொஞ்சக்காலம் பாடுபட்ட பின்பு, அவரே உங்களைச் சீர்ப்படுத்தி, ஸ்திரப்படுத்தி, பலப்படுத்துவார். மீட்டெடுப்பு பெரும்பாலும் உள்ளே தொடங்குகிறது: கண்ணியம், மன்னிப்பு, நம்பிக்கை; சூழ்நிலைகள் மாறுவதற்கு முன்பே. எந்த இடத்தில் அவர் உங்களை மீட்டெடுக்க வேண்டும்?"),
        ]),

        // MARK: The Friend of Sinners

        day(15, p("MAT", 9, 9), also: [p("LUK", 5, 27, 28)], [
            (.en, "Chosen Before You Change",
             "Matthew collected taxes for Rome and was despised by his own people. Jesus walked up to his booth and said two words: “Follow Me.” He did not wait for Matthew to clean up first. You are chosen before you change; the change comes from walking with Him."),
            (.zhHans, "改变之前就被拣选",
             "马太为罗马收税，被自己的同胞鄙视。耶稣走到他的税关前，只说：“跟从我。”祂没有等马太先洗心革面。你在改变之前就被拣选，改变来自与祂同行。"),
            (.ms, "Dipilih Sebelum Berubah",
             "Matius memungut cukai untuk Rom dan dibenci oleh bangsanya sendiri. Yesus datang ke tempat cukainya dan berkata dua perkataan: “Ikutlah Aku.” Dia tidak menunggu Matius berubah dahulu. Kamu dipilih sebelum kamu berubah; perubahan datang apabila berjalan bersama-Nya."),
            (.ta, "மாறுவதற்கு முன்பே தெரிந்துகொள்ளப்பட்டவர்கள்",
             "மத்தேயு ரோமுக்காக வரி வசூலித்தான்; தன் சொந்த ஜனங்களால் வெறுக்கப்பட்டான். இயேசு அவனுடைய ஆயத்துறைக்கு வந்து, “என்னைப் பின்பற்றி வா” என்று மட்டும் சொன்னார். மத்தேயு முதலில் திருந்தும்வரை அவர் காத்திருக்கவில்லை. நீங்கள் மாறுவதற்கு முன்பே தெரிந்துகொள்ளப்பட்டீர்கள்; மாற்றம் அவரோடு நடப்பதிலிருந்து வருகிறது."),
        ]),

        day(16, p("MAT", 9, 10, 13), [
            (.en, "A Seat at the Table",
             "That night Jesus ate at Matthew's house with tax collectors and sinners, and the religious leaders were scandalised. “It is not the healthy who need a doctor, but the sick.” Jesus pulls up a chair for people others avoid. Who could you invite to your table this week?"),
            (.zhHans, "席上有你的位置",
             "那天晚上，耶稣在马太家里与税吏和罪人一同吃饭，宗教领袖们大为不满。“康健的人用不着医生，有病的人才用得着。”耶稣为别人回避的人拉开椅子。这个星期，你可以邀请谁来你的饭桌？"),
            (.ms, "Tempat di Meja",
             "Malam itu Yesus makan di rumah Matius bersama pemungut cukai dan orang berdosa, dan para pemimpin agama tersinggung. “Bukan orang sihat yang memerlukan tabib, tetapi orang sakit.” Yesus menarik kerusi untuk mereka yang dijauhi orang lain. Siapakah yang boleh kamu jemput ke mejamu minggu ini?"),
            (.ta, "பந்தியில் ஒரு இடம்",
             "அன்று இரவு இயேசு மத்தேயுவின் வீட்டில் ஆயக்காரரோடும் பாவிகளோடும் சாப்பிட்டார்; மதத் தலைவர்கள் இடறலடைந்தார்கள். “பிணியாளிகளுக்கே வைத்தியன் வேண்டியதேயல்லாமல், சுகமுள்ளவர்களுக்கு வேண்டியதில்லை.” மற்றவர்கள் தவிர்க்கும் மனிதர்களுக்கு இயேசு இருக்கையை இழுத்துப் போடுகிறார். இந்த வாரம் உங்கள் பந்திக்கு யாரை அழைக்கலாம்?"),
        ]),

        day(17, p("EPH", 2, 4, 5), also: [p("ROM", 5, 8)], [
            (.en, "Rich in Mercy",
             "While we were still sinners, Christ died for us. God did not wait for us to improve before loving us. Because He is rich in mercy, He made us alive when we were dead. His love comes first; our change is the response. Thank Him today for loving you first."),
            (.zhHans, "丰富的怜悯",
             "我们还作罪人的时候，基督为我们死。神没有等我们变好了才爱我们。因祂有丰富的怜悯，在我们死在过犯中的时候，便叫我们活过来。祂的爱在先，我们的改变是回应。今天，为祂先爱你而感谢祂。"),
            (.ms, "Kaya dengan Belas Kasihan",
             "Ketika kita masih berdosa, Kristus mati untuk kita. Tuhan tidak menunggu kita menjadi lebih baik sebelum mengasihi kita. Kerana Dia kaya dengan belas kasihan, Dia menghidupkan kita ketika kita mati. Kasih-Nya datang dahulu; perubahan kita ialah sambutannya. Bersyukurlah kepada-Nya hari ini kerana Dia mengasihimu dahulu."),
            (.ta, "இரக்கத்தில் ஐசுவரியமுள்ளவர்",
             "நாம் பாவிகளாயிருக்கையில் கிறிஸ்து நமக்காக மரித்தார். நாம் திருந்தும்வரை தேவன் நம்மை நேசிக்கக் காத்திருக்கவில்லை. அவர் இரக்கத்தில் ஐசுவரியமுள்ளவராகையால், மரித்தவர்களாயிருந்த நம்மை உயிர்ப்பித்தார். அவருடைய அன்பு முதலில் வருகிறது; நம்முடைய மாற்றம் அதற்கான பதில். உங்களை முதலில் நேசித்ததற்காக இன்று அவருக்கு நன்றி சொல்லுங்கள்."),
        ]),

        day(18, p("MAT", 9, 12, 13), also: [p("ROM", 5, 8)], [
            (.en, "You're Invited",
             "“I have not come to call the righteous, but sinners.” Jesus' guest list is made of people who know they need Him. Belonging comes before becoming. The invitation has your name on it. What keeps you from saying yes?"),
            (.zhHans, "你被邀请了",
             "“我来本不是召义人，乃是召罪人。”耶稣的宾客名单，是由知道自己需要祂的人组成的。先有归属，后有成长。邀请函上写着你的名字，是什么让你迟迟没有回应？"),
            (.ms, "Kamu Dijemput",
             "“Aku datang bukan untuk memanggil orang benar, tetapi orang berdosa.” Senarai tetamu Yesus terdiri daripada mereka yang tahu mereka memerlukan-Nya. Rasa dimiliki datang sebelum perubahan. Jemputan itu tertulis namamu. Apa yang menghalangmu berkata ya?"),
            (.ta, "நீங்கள் அழைக்கப்பட்டிருக்கிறீர்கள்",
             "“நீதிமான்களையல்ல, பாவிகளையே அழைக்க வந்தேன்.” தமக்கு அவர் தேவை என்று அறிந்தவர்களே இயேசுவின் விருந்தினர் பட்டியலில் இருக்கிறார்கள். சேர்ந்திருத்தல் மாறுதலுக்கு முன்பே வருகிறது. அந்த அழைப்பில் உங்கள் பெயர் இருக்கிறது. “சரி” என்று சொல்ல உங்களைத் தடுப்பது எது?"),
        ]),

        // MARK: In the Pain

        day(19, p("ROM", 8, 22, 27), also: [p("PSA", 34, 18)], [
            (.en, "Bringing Your Pain to God",
             "Creation groans, we groan, and the Spirit groans with us in words too deep for speech. Faith does not mean pretending to be fine. Lament is prayer, and God is near the brokenhearted. Tell Him plainly what hurts; when you have no words, the Spirit prays for you."),
            (.zhHans, "把伤痛带给神",
             "受造之物叹息，我们叹息，圣灵也用说不出来的叹息为我们祷告。信心不是假装没事。哀哭也是祷告，神靠近伤心的人。坦白告诉祂哪里痛；当你说不出话时，圣灵替你祷告。"),
            (.ms, "Membawa Kesakitan kepada Tuhan",
             "Ciptaan mengeluh, kita mengeluh, dan Roh juga mengeluh bersama kita dengan keluhan yang tidak terucapkan. Iman bukan berpura-pura semuanya baik. Ratapan juga doa, dan Tuhan dekat kepada orang yang patah hati. Beritahu Dia dengan terus terang apa yang menyakitkan; apabila kamu kehilangan kata-kata, Roh berdoa untukmu."),
            (.ta, "உங்கள் வேதனையைத் தேவனிடம் கொண்டுவருதல்",
             "சிருஷ்டி தவிக்கிறது, நாம் தவிக்கிறோம், ஆவியானவரும் வாக்குக்கடங்காத பெருமூச்சுகளோடு நமக்காக வேண்டிக்கொள்கிறார். விசுவாசம் என்பது ஒன்றுமில்லாததுபோல் நடிப்பது அல்ல. புலம்பலும் ஜெபமே; நொறுங்குண்ட இருதயமுள்ளவர்களுக்குத் தேவன் சமீபமாயிருக்கிறார். எது வலிக்கிறது என்று அவரிடம் வெளிப்படையாகச் சொல்லுங்கள்; வார்த்தைகள் இல்லாதபோது ஆவியானவர் உங்களுக்காக ஜெபிக்கிறார்."),
        ]),

        day(20, p("JHN", 11, 1, 44), [
            (.en, "Jesus Wept",
             "Jesus knew He was about to raise Lazarus, yet at the tomb He wept with Mary and Martha. He did not rush past their grief to the miracle. The One who has power over death also sits with us in sorrow. If you are grieving today, you are not grieving alone."),
            (.zhHans, "耶稣哭了",
             "耶稣知道祂就要叫拉撒路复活，但在坟墓前，祂仍与马利亚和马大一同哭泣。祂没有越过她们的悲伤直奔神迹。那掌管死亡的主，也在悲伤中与我们同坐。如果你今天正在哀伤，你不是独自哀伤。"),
            (.ms, "Yesus Menangis",
             "Yesus tahu Dia akan membangkitkan Lazarus, namun di kubur Dia menangis bersama Maria dan Marta. Dia tidak tergesa-gesa melepasi kesedihan mereka untuk terus kepada mukjizat. Dia yang berkuasa atas maut juga duduk bersama kita dalam dukacita. Jika kamu berduka hari ini, kamu tidak berduka seorang diri."),
            (.ta, "இயேசு கண்ணீர்விட்டார்",
             "லாசருவை உயிரோடெழுப்பப்போவதை இயேசு அறிந்திருந்தும், கல்லறையருகே மரியாளோடும் மார்த்தாளோடும் கண்ணீர்விட்டார். அவர்கள் துக்கத்தைக் கடந்து அற்புதத்திற்கு அவர் விரைந்து செல்லவில்லை. மரணத்தின்மேல் அதிகாரமுள்ளவர், துக்கத்தில் நம்மோடு உட்காருகிறவருமாயிருக்கிறார். இன்று நீங்கள் துக்கத்தில் இருந்தால், நீங்கள் தனியாகத் துக்கப்படவில்லை."),
        ]),

        day(21, p("ROM", 8, 31, 39), [
            (.en, "The Presence of Jesus",
             "“Why?” is an honest question, and God can handle it. But Paul turns to another one: “Who shall separate us from the love of Christ?” Trouble, hardship, danger: none of it can. When you cannot see the reason, you can still know His presence. Read verses 38–39 slowly and add your own worries to the list."),
            (.zhHans, "耶稣的同在",
             "“为什么？”是个诚实的问题，神承受得起。但保罗转向另一个问题：“谁能使我们与基督的爱隔绝呢？”患难、困苦、危险，都不能。当你看不见原因时，你仍能认识祂的同在。慢慢读第38–39节，把你自己的忧虑也放进那份清单里。"),
            (.ms, "Kehadiran Yesus",
             "“Mengapa?” ialah soalan yang jujur, dan Tuhan mampu menerimanya. Tetapi Paulus beralih kepada soalan lain: “Siapakah yang dapat memisahkan kita daripada kasih Kristus?” Kesusahan, kesukaran, bahaya: tiada satu pun. Apabila kamu tidak nampak sebabnya, kamu masih boleh mengenali kehadiran-Nya. Bacalah ayat 38–39 perlahan-lahan dan masukkan kebimbanganmu sendiri ke dalam senarai itu."),
            (.ta, "இயேசுவின் பிரசன்னம்",
             "“ஏன்?” என்பது ஒரு நேர்மையான கேள்வி; தேவன் அதைத் தாங்க வல்லவர். ஆனால் பவுல் வேறொரு கேள்விக்குத் திரும்புகிறார்: “கிறிஸ்துவின் அன்பைவிட்டு நம்மைப் பிரிப்பவன் யார்?” உபத்திரவமோ, நெருக்கமோ, ஆபத்தோ, ஒன்றும் பிரிக்க முடியாது. காரணத்தை நீங்கள் காணமுடியாதபோதும், அவருடைய பிரசன்னத்தை அறிய முடியும். 38–39 வசனங்களை மெதுவாக வாசித்து, உங்கள் சொந்தக் கவலைகளையும் அந்தப் பட்டியலில் சேர்த்துக்கொள்ளுங்கள்."),
        ]),

        day(22, p("2CO", 12, 7, 10), also: [p("ROM", 8, 18), p("REV", 21, 1, 5)], [
            (.en, "Hope for Today, Hope for Tomorrow",
             "Paul asked three times for his thorn to be removed. Jesus answered, “My grace is sufficient for you.” That is hope for today. One day He will wipe away every tear and make all things new. That is hope for tomorrow. Hold on to both as you face this week."),
            (.zhHans, "今天的盼望，明天的盼望",
             "保罗三次求主把那根刺挪去。耶稣回答：“我的恩典够你用的。”这是今天的盼望。有一天，祂要擦去一切的眼泪，将一切都更新。这是明天的盼望。面对这个星期，两样都要紧紧抓住。"),
            (.ms, "Harapan untuk Hari Ini dan Esok",
             "Paulus meminta tiga kali supaya duri dalam dagingnya diambil. Yesus menjawab, “Kasih kurnia-Ku cukup bagimu.” Itulah harapan untuk hari ini. Suatu hari kelak, Dia akan menghapuskan setiap air mata dan menjadikan segala sesuatu baru. Itulah harapan untuk esok. Peganglah kedua-duanya ketika menghadapi minggu ini."),
            (.ta, "இன்றைக்கும் நாளைக்கும் நம்பிக்கை",
             "தன் முள்ளை நீக்கும்படி பவுல் மூன்றுமுறை வேண்டிக்கொண்டார். இயேசு, “என் கிருபை உனக்குப் போதும்” என்று பதில் சொன்னார். அது இன்றைக்கான நம்பிக்கை. ஒருநாள் அவர் எல்லாக் கண்ணீரையும் துடைத்து, எல்லாவற்றையும் புதிதாக்குவார். அது நாளைக்கான நம்பிக்கை. இந்த வாரத்தை எதிர்கொள்ளும்போது இரண்டையும் பற்றிக்கொள்ளுங்கள்."),
        ]),

        // MARK: Questions and Doubt

        day(23, p("JHN", 3, 1, 10), [
            (.en, "Can I Follow Jesus and Still Have Questions?",
             "Nicodemus came at night, full of questions, and Jesus did not send him away. He answered with even bigger ideas: being born again, the Spirit moving like the wind. Questions are not the opposite of faith; they can be the road to it. Write down one question you would ask Jesus face to face."),
            (.zhHans, "跟随耶稣还能有疑问吗？",
             "尼哥底母夜里来，满心疑问，耶稣没有打发他走，反而用更大的真理回答他：重生，以及如风一般的圣灵。疑问不是信心的反面，它可以是通往信心的路。写下一个你想当面问耶稣的问题。"),
            (.ms, "Bolehkah Aku Mengikut Yesus dan Masih Ada Soalan?",
             "Nikodemus datang pada waktu malam dengan penuh soalan, dan Yesus tidak menghalaunya. Dia menjawab dengan idea yang lebih besar: dilahirkan semula, dan Roh yang bergerak seperti angin. Soalan bukan lawan kepada iman; ia boleh menjadi jalan menuju iman. Tuliskan satu soalan yang ingin kamu tanya Yesus secara bersemuka."),
            (.ta, "கேள்விகளோடும் இயேசுவைப் பின்பற்றலாமா?",
             "நிக்கொதேமு கேள்விகள் நிறைந்தவனாய் இரவில் வந்தான்; இயேசு அவனைத் திருப்பி அனுப்பவில்லை. இன்னும் பெரிய சத்தியங்களால் பதில் சொன்னார்: மறுபடியும் பிறத்தல், காற்றைப்போல் அசையும் ஆவியானவர். கேள்விகள் விசுவாசத்திற்கு எதிரானவை அல்ல; அவை விசுவாசத்திற்குச் செல்லும் பாதையாகவும் இருக்கலாம். இயேசுவிடம் நேருக்குநேர் கேட்க விரும்பும் ஒரு கேள்வியை எழுதுங்கள்."),
        ]),

        day(24, p("JHN", 3, 11, 21), [
            (.en, "Trust Before Understanding",
             "Nicodemus did not understand everything Jesus said, and neither do we. But John 3:16 gives the heart of it: God so loved the world that He gave His Son. We trust a person before we understand all His ways. What do you know about Jesus' character that helps you trust Him with what you don't yet understand?"),
            (.zhHans, "先信靠，后明白",
             "尼哥底母并没有完全明白耶稣的话，我们也一样。但约翰福音3:16道出了核心：神爱世人，甚至将祂的独生子赐给他们。我们先信靠一个人，然后才明白祂的一切作为。你所认识的耶稣的品格，怎样帮助你在还不明白的事上信靠祂？"),
            (.ms, "Percaya Sebelum Memahami",
             "Nikodemus tidak memahami semua yang Yesus katakan, dan begitu juga kita. Tetapi Yohanes 3:16 memberikan intinya: Tuhan begitu mengasihi dunia sehingga Dia memberikan Anak-Nya. Kita mempercayai seseorang sebelum kita memahami semua jalan-Nya. Apa yang kamu tahu tentang watak Yesus yang membantumu mempercayai-Nya dalam perkara yang belum kamu fahami?"),
            (.ta, "புரிந்துகொள்வதற்கு முன் நம்புதல்",
             "இயேசு சொன்னதையெல்லாம் நிக்கொதேமு புரிந்துகொள்ளவில்லை; நாமும் அப்படித்தான். ஆனால் யோவான் 3:16 அதன் இருதயத்தைச் சொல்லுகிறது: தேவன் தம்முடைய குமாரனைத் தந்தருளி, இவ்வளவாய் உலகத்தில் அன்புகூர்ந்தார். ஒருவருடைய வழிகளையெல்லாம் புரிந்துகொள்வதற்கு முன்பே நாம் அவரை நம்புகிறோம். இயேசுவின் குணத்தைப் பற்றி நீங்கள் அறிந்தவற்றில், இன்னும் புரியாதவற்றில் அவரை நம்ப உதவுவது எது?"),
        ]),

        day(25, p("MRK", 9, 14, 29), [
            (.en, "Help My Unbelief",
             "A desperate father prayed one of the most honest prayers in the Gospels: “I believe; help my unbelief!” Jesus did not demand perfect faith first. He healed the boy. You can bring Him your faith and your doubt in the same breath. Pray that father's prayer today."),
            (.zhHans, "求主帮助我的不信",
             "一位走投无路的父亲，说出了福音书里最诚实的祷告之一：“我信！但我信不足，求主帮助！”耶稣没有要求他先有完美的信心，祂医好了那孩子。你可以同时把信心和疑惑带到祂面前。今天，就用那位父亲的祷告来祷告。"),
            (.ms, "Tolonglah Ketidakpercayaanku",
             "Seorang bapa yang terdesak mengucapkan salah satu doa paling jujur dalam Injil: “Aku percaya; tolonglah ketidakpercayaanku!” Yesus tidak menuntut iman yang sempurna dahulu. Dia menyembuhkan budak itu. Kamu boleh membawa iman dan keraguanmu kepada-Nya serentak. Doakanlah doa bapa itu hari ini."),
            (.ta, "என் அவிசுவாசம் நீங்க உதவிசெய்யும்",
             "நம்பிக்கையிழந்த ஒரு தகப்பன் சுவிசேஷங்களிலேயே மிக நேர்மையான ஜெபங்களில் ஒன்றைச் சொன்னான்: “விசுவாசிக்கிறேன், என் அவிசுவாசம் நீங்கும்படி உதவிசெய்யும்!” முதலில் பூரண விசுவாசம் வேண்டும் என்று இயேசு கேட்கவில்லை; அவர் அந்தப் பையனைக் குணமாக்கினார். உங்கள் விசுவாசத்தையும் சந்தேகத்தையும் ஒரே நேரத்தில் அவரிடம் கொண்டுவரலாம். இன்று அந்தத் தகப்பனின் ஜெபத்தை ஜெபியுங்கள்."),
        ]),

        day(26, p("JHN", 20, 24, 29), also: [p("JHN", 3, 16, 17), p("JER", 29, 13)], [
            (.en, "Keep Seeking, Keep Following",
             "Thomas said he would not believe without seeing the wounds. A week later Jesus came back for him and said, “Put your finger here.” Honest seeking is not cynicism, and Jesus meets seekers. “You will seek Me and find Me when you seek Me with all your heart.” Keep seeking."),
            (.zhHans, "继续寻求，继续跟随",
             "多马说，若不看见那钉痕，他总不信。过了八天，耶稣特地为他再来，说：“伸过你的指头来。”诚实的寻求不是愤世嫉俗，耶稣会与寻求的人相遇。“你们寻求我，若专心寻求我，就必寻见。”继续寻求吧。"),
            (.ms, "Terus Mencari, Terus Mengikut",
             "Tomas berkata dia tidak akan percaya tanpa melihat luka itu. Seminggu kemudian Yesus datang semula untuknya dan berkata, “Letakkan jarimu di sini.” Mencari dengan jujur bukan sinis, dan Yesus menemui mereka yang mencari. “Kamu akan mencari Aku dan menemukan Aku, apabila kamu mencari Aku dengan segenap hatimu.” Teruslah mencari."),
            (.ta, "தொடர்ந்து தேடுங்கள், தொடர்ந்து பின்பற்றுங்கள்",
             "காயங்களைக் காணாமல் விசுவாசிக்கமாட்டேன் என்று தோமா சொன்னான். எட்டு நாளைக்குப்பின் இயேசு அவனுக்காகவே மறுபடியும் வந்து, “உன் விரலை இங்கே நீட்டு” என்றார். நேர்மையாகத் தேடுவது அவநம்பிக்கை அல்ல; தேடுகிறவர்களை இயேசு சந்திக்கிறார். “உங்கள் முழு இருதயத்தோடும் என்னைத் தேடினீர்களானால், என்னைத் தேடுகையில் கண்டுபிடிப்பீர்கள்.” தொடர்ந்து தேடுங்கள்."),
        ]),

        // MARK: Following

        day(27, p("LUK", 9, 57, 62), [
            (.en, "More Than an Addition",
             "People offered to follow Jesus: after they buried a father, after they said goodbye. Jesus' replies sound hard because He is not asking to be one more thing in a busy life. He asks to be Lord of the whole life. What “first let me…” do you keep saying to Him?"),
            (.zhHans, "不只是多加一项",
             "有人说愿意跟从耶稣：等埋葬了父亲、等辞别了家人以后。耶稣的回答听来严厉，因为祂不是要在你忙碌的生活中多占一个位置，祂要作你整个生命的主。你一直对祂说的“容我先……”是什么？"),
            (.ms, "Lebih daripada Tambahan",
             "Ada orang menawarkan diri untuk mengikut Yesus: selepas mengebumikan bapa, selepas mengucapkan selamat tinggal. Jawapan Yesus kedengaran keras kerana Dia tidak meminta untuk menjadi satu lagi perkara dalam hidup yang sibuk. Dia meminta untuk menjadi Tuhan atas seluruh hidup. Apakah “izinkan aku dahulu…” yang sering kamu katakan kepada-Nya?"),
            (.ta, "ஒரு கூடுதல் அம்சத்திற்கும் மேலானவர்",
             "சிலர் இயேசுவைப் பின்பற்ற முன்வந்தார்கள்: தகப்பனை அடக்கம்பண்ணின பிறகு, விடைபெற்ற பிறகு. இயேசுவின் பதில்கள் கடினமாகத் தோன்றுகின்றன, ஏனெனில் பரபரப்பான வாழ்க்கையில் இன்னும் ஒரு காரியமாக இருக்க அவர் கேட்கவில்லை. முழு வாழ்க்கைக்கும் ஆண்டவராக இருக்கக் கேட்கிறார். “முதலில் நான்…” என்று நீங்கள் அவரிடம் சொல்லிக்கொண்டிருப்பது எது?"),
        ]),

        day(28, p("MRK", 10, 17, 22), [
            (.en, "The Cost of Holding On",
             "Jesus looked at the rich young man and loved him, then asked him to let go of what he held tightest. He went away sad, because he had great wealth. Jesus asks for our open hands not to make us poorer, but to give us Himself. What are your hands closed around today?"),
            (.zhHans, "紧抓不放的代价",
             "耶稣看着那富有的年轻人，就爱他，然后请他放下他抓得最紧的东西。他就忧忧愁愁地走了，因为他的产业很多。耶稣要我们张开双手，不是要我们更贫穷，而是要把祂自己给我们。今天你的手紧紧握住的是什么？"),
            (.ms, "Harga Berpaut",
             "Yesus memandang pemuda kaya itu dan mengasihinya, kemudian meminta dia melepaskan apa yang paling erat digenggamnya. Dia pergi dengan sedih kerana hartanya banyak. Yesus meminta tangan kita terbuka bukan untuk menjadikan kita lebih miskin, tetapi untuk memberikan diri-Nya kepada kita. Apakah yang sedang digenggam erat oleh tanganmu hari ini?"),
            (.ta, "பற்றிக்கொண்டிருப்பதன் விலை",
             "இயேசு அந்த ஐசுவரியமுள்ள வாலிபனைப் பார்த்து அவனிடத்தில் அன்புகூர்ந்தார்; பின்பு அவன் இறுக்கிப் பிடித்திருந்ததை விட்டுவிடும்படி கேட்டார். அவனுக்கு மிகுந்த ஆஸ்தி இருந்தபடியால் துக்கத்தோடே போய்விட்டான். நம்மை ஏழையாக்குவதற்கல்ல, தம்மையே நமக்குக் கொடுப்பதற்காகவே இயேசு திறந்த கைகளைக் கேட்கிறார். இன்று உங்கள் கைகள் எதை இறுக்கிப் பிடித்திருக்கின்றன?"),
        ]),

        day(29, p("MAT", 16, 24, 26), also: [p("PHP", 3, 7, 11)], [
            (.en, "The Greatest Exchange",
             "“What good is it to gain the whole world, yet forfeit your soul?” Paul counted his impressive résumé as loss compared with knowing Christ. Surrender is not a loss; it is an exchange, trading what can't satisfy for the One who does. Name one thing you could trade for more of Him."),
            (.zhHans, "最大的交换",
             "“人若赚得全世界，赔上自己的生命，有什么益处呢？”保罗把他亮眼的履历都看作有损的，因为以认识基督为至宝。降服不是损失，而是交换：用不能满足人的，换取那位能满足人的。说出一样你可以拿来交换、好更多得着祂的东西。"),
            (.ms, "Pertukaran Terbesar",
             "“Apakah gunanya seseorang memperoleh seluruh dunia tetapi kehilangan nyawanya?” Paulus menganggap semua pencapaiannya yang hebat sebagai rugi berbanding mengenal Kristus. Penyerahan bukan kerugian; ia satu pertukaran, menukar yang tidak memuaskan dengan Dia yang memuaskan. Namakan satu perkara yang boleh kamu tukar untuk lebih mengenal-Nya."),
            (.ta, "மாபெரும் பரிமாற்றம்",
             "“மனுஷன் உலகமுழுவதையும் ஆதாயப்படுத்திக்கொண்டாலும், தன் ஜீவனை நஷ்டப்படுத்தினால் அவனுக்கு லாபம் என்ன?” கிறிஸ்துவை அறிவதோடு ஒப்பிடும்போது, தன் சிறப்பான சாதனைகளையெல்லாம் நஷ்டமென்று பவுல் எண்ணினார். ஒப்புக்கொடுத்தல் இழப்பு அல்ல; அது ஒரு பரிமாற்றம்: திருப்தி தராதவற்றைக் கொடுத்து, திருப்தி தருகிறவரைப் பெறுதல். அவரை இன்னும் அதிகமாய் அறிய நீங்கள் கொடுக்கக்கூடிய ஒன்றைப் பெயரிடுங்கள்."),
        ]),

        day(30, p("JHN", 21, 18, 22), [
            (.en, "The Next Right Step",
             "After the resurrection, Peter asked Jesus what would happen to John. Jesus said, “What is that to you? You follow Me.” You don't need to see the whole road, or anyone else's. You only need the next step with Him. As this plan ends, what is your next step, and who in your group will walk it with you?"),
            (.zhHans, "下一步",
             "复活之后，彼得问耶稣约翰将来会怎样。耶稣说：“与你何干？你跟从我吧！”你不需要看清整条路，也不需要知道别人的路。你只需要与祂同行下一步。在这个计划结束时，你的下一步是什么？小组里谁会和你一起走？"),
            (.ms, "Langkah Seterusnya",
             "Selepas kebangkitan, Petrus bertanya Yesus apa yang akan berlaku kepada Yohanes. Yesus berkata, “Apa urusanmu? Ikutlah Aku.” Kamu tidak perlu melihat seluruh jalan, atau jalan orang lain. Kamu hanya perlukan langkah seterusnya bersama-Nya. Ketika rancangan ini berakhir, apakah langkah seterusnya, dan siapa dalam kumpulanmu yang akan berjalan bersamamu?"),
            (.ta, "அடுத்த சரியான அடி",
             "உயிர்த்தெழுதலுக்குப் பின்பு, யோவானுக்கு என்ன நடக்கும் என்று பேதுரு இயேசுவிடம் கேட்டான். இயேசு, “உனக்கென்ன, நீ என்னைப் பின்பற்றி வா” என்றார். முழுப் பாதையையோ, வேறொருவருடைய பாதையையோ நீங்கள் காண வேண்டியதில்லை. அவரோடு அடுத்த அடி மட்டுமே உங்களுக்குத் தேவை. இந்தத் திட்டம் முடியும்போது, உங்கள் அடுத்த அடி என்ன? உங்கள் குழுவில் யார் உங்களோடு நடப்பார்கள்?"),
        ]),
    ]
}

// MARK: - Catalog

/// Every plan the Plan tab can switch between. Add new plans here.
enum PlanCatalog {
    static let all: [CanonicalPlan] = [SeedPlanData.plan, MeetJesusPlanData.plan]

    static func plan(id: String?) -> CanonicalPlan {
        all.first { $0.id == id } ?? SeedPlanData.plan
    }
}
