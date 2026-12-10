"""Reproducible subject indexing. IDs, questions, answers and exam membership stay intact.

Review overrides live beside the raw source; release assets remain encrypted.
Rules use the question stem, never incorrect answer options. Unmatched stems use
the correct answer/explanation, then require explicit review (no catch-all topic).
"""
import csv
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "tool/content_sources/uk-bank.json"
REVIEW = ROOT / "tool/content_sources/library-review.json"
CHAPTERS = {
    1: "The values and principles of the UK",
    2: "What is the UK?",
    3: "A long and illustrious history",
    4: "A modern, thriving society",
    5: "The UK government, the law and your role",
}
TOPICS = {
    "extra": (0, "General knowledge"),
    "values": (1, "Values and responsibilities"),
    "citizenship": (1, "Becoming a citizen"),
    "nations": (2, "Nations and dependencies"),
    "early": (3, "Early Britain"),
    "medieval": (3, "The Middle Ages"),
    "tudors": (3, "The Tudors and Stuarts"),
    "global": (3, "A global power"),
    "twentieth": (3, "The 20th century"),
    "postwar": (3, "Britain since 1945"),
    "inventions": (3, "Science and inventions"),
    "today": (4, "The UK today"),
    "religion": (4, "Religion"),
    "traditions": (4, "Customs and traditions"),
    "sport": (4, "Sport"),
    "arts": (4, "Arts and culture"),
    "leisure": (4, "Leisure"),
    "places": (4, "Places of interest"),
    "democracy": (5, "The development of British democracy"),
    "constitution": (5, "The British constitution"),
    "government": (5, "Government and elections"),
    "international": (5, "International institutions"),
    "law": (5, "Respecting the law"),
    "community": (5, "Your role in the community"),
}

# Specific events/people precede broad modern institutional vocabulary.
RULES = [
    ("traditions", r"han+uk+ah|vaisakhi|welsh cakes|traditional welsh food"),
    ("arts", r"the daffodils|wordsworth"),
    ("twentieth", r"richard austen butler"),
    ("law", r"chief constable|driv.{0,25}licen|foreign licen|vehicle"),

    ("leisure", r"gardening|kew gardens|sissinghurst|bodnant|mount stewart|veterinar|pets|social networking|soap opera"),
    ("sport", r"cricket|batting|bowling|rugby|tennis|football|olympic|paralympic"),
    ("government", r"civil serv"),
    ("international", r"\bun\b|united nations|commonwealth|european (?:union|economic|council|convention)"),

    ("traditions", r"christmas|\beaster\b|diwali|\beid\b|ramadan|\blent\b|ash wednesday|halloween|bonfire night|boxing day|new year|remembrance day|remembrance sunday|trooping|patron saint|national flower"),
    ("arts", r"national eisteddfod|pantomime|\bproms\b|olivier|mousetrap|cinematograph|national gallery|national galleries|tate (?:britain|modern)|movie|painted"),
    ("today", r"workforce|pence|highest value (?:note|banknote)|largest lake|river flows|north.south extent"),
    ("law", r"moped|mopped|dvla|r.? plate|arranged marriage|fair trial|right to life|rape|consent|dog.{0,30}(?:collar|wear)|wine with a meal|driver"),
    ("community", r"pdsa|dispensary for sick animals|gcse|a.level"),
    ("early", r"separated from the continent|10,000 years"),
    ("medieval", r"statute of rhuddlan|william caxton|bayeux tapestry"),
    ("global", r"bessemer|huguenot|fenians|james cook|railway|sake dean|curry hous"),
    ("twentieth", r"second world war|battle of the somme|dunkirk|germany.{0,20}(?:invad|invasion)|poland.{0,20}1939|ireland.{0,25}divided"),
    ("postwar", r"concorde|kuwait|yugoslavia|troops.{0,20}iraq|post.war economic|ireland.{0,20}republic|falkland islands.{0,20}invad|join.{0,20}eec"),
    ("sport", r"bannister|ski (?:centre|slope)|sail (?:single|around)|sail.{0,25}single.hand|macarthur|knox.johnston|chichester|world cup"),
    ("arts", r"arthur conan doyle|sherlock holmes|cent(?:re|er).{0,20}(?:glasgow|greenwich)|cenotaph.{0,25}design|war memorial|social networking"),

    ("early", r"stone age|bronze age|iron age|first (?:people|farmers)|hunter.gather|prehistoric|roman (?:rule|empire|invasion|times|emperor)|romans|boudic|hadrian|anglo.saxon|danelaw|viking|sutton hoo|canute|king alfred|alfred the great|jutes|\bpicts\b|st augustine|saint augustine"),
    ("medieval", r"1066|hastings|william (?:the conqueror|of normandy)|\bnormans?\b|domesday|feudal|middle ages|medieval|magna carta|king john|black death|bubonic|peasants?. revolt|hundred years|agincourt|wars? of the roses|robert the bruce|william wallace|bannockburn|chaucer|canterbury tales|owain glynd"),
    ("tudors", r"tudor|henry viii|henry vii\b|elizabeth i\b|mary.{0,10}(?:stuart|scots|queen)|mary i\b|edward vi\b|spanish armada|francis drake|walter raleigh|civil war|charles i\b|charles ii\b|james i\b|james ii\b|james vi\b|cromwell|roundheads|cavaliers|restoration|glorious revolution|habeas corpus|bill of rights|divine right|book of common prayer|gunpowder plot|great fire|great plague|boyne|william of orange|union of the crowns|reformation|puritan|covenanter"),
    ("global", r"industrial revolution|victoria|crimean|nightingale|mary seacole|adam smith|david hume|enlightenment|watt\b|arkwright|stephenson|brunel|trafalgar|waterloo|napoleon|nelson\b|wellington|iron duke|slav(?:e|ery)|abolition|emancipation|william wilberforce|robert burns|highland clearances|crofts|glencoe|jacobite|charles edward|bonnie prince|culloden|1707|1801|acts? of union|act of union|american colon|american.{0,20}independence|irish.{0,20}famine|potato.{0,20}(?:famine|crop)|corn laws|east india|british empire|rotten borough|peterloo|florence|boer war|queen anne|robert walpole|first prime minister|first person.{0,30}prime minister"),
    ("twentieth", r"first world war|world war (?:i\b|ii\b|one|two|1|2)|wwi|wwii|battle of (?:britain|somme)|the blitz|d.day|normandy|churchill|hitler|chamberlain|edward viii|abdica|great depression|treaty of versailles|suffrag|pankhurst|women.{0,30}(?:vote|voting|suffrage)|nancy astor|irish free state|home rule|irish.{0,20}(?:independence|partition)|r\.? a\.? butler|1944.{0,15}education|rationing|great war|allied powers|cenotaph.{0,20}(?:built|design)"),
    ("postwar", r"1945|1948|nhs.{0,30}(?:founded|introduc|establish)|national health service.{0,30}(?:founded|introduc|establish)|attlee|bevan|thatcher|iron lady|first female prime minister|first woman prime minister|blair|decolon|windrush|good friday|belfast agreement|falklands war|diamond jubilee|queen elizabeth ii|queen.{0,20}(?:jubilee|coronat)|elizabeth ii.{0,20}(?:married|become|reign|coronat)|prince philip|people.s princess|princess diana|joined? the (?:eec|european)|leave the european|brexit|european.{0,20}(?:join|leave)|devol.{0,30}(?:1997|1998|1999)|scottish parliament.{0,20}(?:formed|establish)|welsh assembly.{0,20}(?:establish|formed)"),
    ("inventions", r"discover|invent|scientist|isaac newton|darwin|evolution|penicillin|fleming|vaccin|smallpox|jenner|\bdna\b|\bcrick\b|watson|franklin|tim berners|world wide web|turing|babbage|lovelace|radar|jet engine|hovercraft|mri|magnetic resonance|dolly|clon|john logie baird|frank whittle|gravitation|gravity|parliament.{0,15}steam engine"),
    ("democracy", r"chartist|reform act|1832|1918.{0,25}(?:vot|franchise)|1928.{0,25}(?:vot|franchise)|democracy.{0,20}(?:develop|origin)|voting.{0,20}(?:reform|histor)|equal.{0,20}(?:voting|vote)"),
    ("values", r"british value|core value|fundamental (?:value|principle)|individual liberty|tolerance|mutual respect|responsibilit.{0,25}(?:citizen|resident)|responsibility.{0,25}(?:citizen|resident)|democratic value|freedom of (?:speech|belief|religion)|freedoms?.{0,20}(?:enjoy|protect)|respect.{0,20}(?:belief|religion|opinion)|principles.{0,20}(?:british|uk)|important part of the uk character"),
    ("citizenship", r"apply.{0,20}(?:citizenship|british citizen)|citizenship.{0,20}(?:apply|require|test|ceremon)|becom.{0,20}(?:citizen|permanent resident)|life in the uk test|oath|affirmation|allegiance|naturalisation"),
    ("nations", r"countries.{0,25}(?:make up|form).{0,15}(?:united kingdom|\buk\b|great britain)|part of (?:the )?(?:uk|united kingdom|great britain)|great britain.{0,25}(?:include|consist|compris|refer)|crown depend|channel islands|isle of man|overseas territor|official name of (?:the country|the uk|britain)|united kingdom.{0,15}(?:consist|compris|made up)|difference between.{0,20}(?:britain|kingdom)|british isles"),
    ("international", r"commonwealth|united nations|\bnato\b|european union|european economic|council of europe|security council|international.{0,20}(?:organisation|organization|institution)|european parliament|brussels|human rights.{0,15}(?:court|convention)"),
    ("government", r"prime minister|cabinet|minister|house of (?:commons|lords)|parliament|\bmp\b|\bmps\b|constituen|election|electoral|vot(?:e|er|es|ing)|councill?or|local council|local authorit|devolved|devolution|senedd|assembly|civil serv|politic|\btories\b|opposition|speaker|10 downing|chequers|\bgovernment\b|democra|mayor|hustings|backbench|whip|chancellor"),
    ("constitution", r"constitution|head of state|monarch|the king|royal assent|crown.{0,20}(?:role|power)|\bheirs?\b|line of succession|king charles|national anthem|god save|king.{0,20}(?:advise|warn|encourage)|queen.{0,20}(?:advise|warn|encourage)"),
    ("law", r"illegal|legal|law\b|laws|police|court|\bjury\b|\bjuror|magistrat|justice|judiciary|judge|solicitor|barrister|crime|criminal|offence|prison|arrest|prosecut|discriminat|forced marriage|domestic violence|terroris|small claims|tribunal|tobacco|cigarette|alcohol|drinking age|pub.{0,20}(?:age|18)|lottery.{0,20}(?:age|ticket)|driving licence|driving license|car insurance|mot\b|road tax|speed limit|seat belt|traffic|emergency|999|112|101\b|stop and search|rights.{0,20}(?:protect|equal)"),
    ("religion", r"religion|religious|christian|church|bishop|archbishop|moderator|anglican|presbyterian|baptist|methodist|catholic|protestant|muslim|mosque|synagogue|temple|sikh|hindu|buddhis|jewish|judaism|atheist|agnostic"),
    ("traditions", r"patron saint|st george|st andrew|st david|st patrick|saint george|saint andrew|saint david|saint patrick|national flower|flower.{0,20}(?:associat|emblem)|thistle|shamrock|daffodil|union (?:jack|flag)|country.s flag|colou?rs.{0,20}flag|christmas|\beaster\b|diwali|\beid\b|ramadan|\blent\b|ash wednesday|halloween|bonfire|guy fawkes|boxing day|new year|remembrance|popp(?:y|ies)|bank holiday|public holiday|father.s day|mother.s day|april fool|valentine|trooping|traditional food|roast beef|ulster fry|haggis|national day|remembrance sunday|hogmanay|pancake|shrove tuesday|burns night"),
    ("sport", r"\bsport|olympic|paralympic|football|rugby|cricket|golf|tennis|wimbledon|horse rac|grand national|royal ascot|boxing|formula (?:one|1)|motor.?car rac|motor rac|fishing|angling|athlet|\brow(?:ing|er)|cycl(?:ing|ist)|swimm|sailing|badminton|squash|darts|snooker|rain stopped play|premier league|tour de france"),
    ("arts", r"wrote|written|writer|\bauthors?\b|novel|poet|poem|poetry|shakespeare|dickens|austen|tolkien|hardy|bront|harry potter|j k rowling|literature|literary|playwright|hamlet|romeo|juliet|canterbury|beowulf|milton|wordsworth|tennyson|kipling|keats|byron|siegfried|wilfred owen|blake|philip larkin|dylan thomas|music|musician|composer|beatles|rolling stones|rock band|pop band|\boperas?\b|orchestra|symphon|proms|britten|handel|elgar|holst|purcell|theatr|theater|pantomime|cinema|film|\bactor\b|actress|director|charlie chaplin|hitchcock|bafta|academy award|oscar|\bart\b|\barts\b|artist|paint(?:er|ing)|gainsborough|turner|constable|hockney|sculpt|ballet|\bdance\b|festival.{0,20}(?:edinburgh|music)|architect|wren|st paul|christopher"),
    ("leisure", r"bbc|tv|television|licence|license|radio|broadcast|newspaper|media|pub game|pubs|public house|gardening|allotment|leisure|betting|lottery|walking|hiking|rambl|national trust|historic scotland|english heritage"),
    ("places", r"stonehenge|giant.s causeway|tower of london|buckingham palace|palace|westminster abbey|castle|lake district|snowdonia|snowdon|ben nevis|loch lomond|trossachs|big ben|london eye|millennium|eden project|brecon|national park|monument|landmark|tourist|tourism|botanic garden|hadrian.s wall|salisbury plain|trafalgar square"),
    ("community", r"national citizen service|charit|volunteer|voluntary|community|neighbour|neighbor|help.{0,15}(?:people|children|elderly)|fundrais|blood don|organ don|red cross|oxfam|nspcc|nspcc|\bage uk\b|rspca|citizens advice|nhs|national health service|gp\b|general practitioner|doctor|healthcare|ambulance|tax\b|taxes|taxation|hmrc|national insurance|workplace|employ|trade union|jobcentre|school|education|university|college|higher education|student|training|childcare|child care|recycl|environment|waste|rubbish|benefit|\bpensions?\b|council tax|housing|landlord|tenant|tenancy|\brent(?:ed|ing)?\b|own.{0,10}business"),
    ("today", r"capital|city|cities|population|census|ethnic|minority|minorities|language|welsh|gaelic|scots|currency|coin|banknote|pound sterling|geograph|longest river|highest mountain|great britain|north(?:ern)? europe|europe.{0,20}(?:locat|north|west)|largest (?:country|island)|smallest country|largest country|national animal|regions|counties|motorway|channel tunnel|gmt|greenwich mean|british summer time"),
]


def normal(text):
    return re.sub(r"\s+", " ", text.lower().replace("’", "'").replace("–", "-").replace("‐", "-"))


def main():
    data = json.loads(SOURCE.read_text(encoding="utf-8"))
    overrides = json.loads(REVIEW.read_text(encoding="utf-8")) if REVIEW.exists() else {}
    pending, audit = [], []
    for q in data["questions"]:
        found = None
        if str(q["id"]) in overrides:
            found = (overrides[str(q["id"])]["topic"], "review: " + overrides[str(q["id"])]["reason"])
        else:
            for field, text in [
                ("stem", q["text"]),
                ("correct answer", " ".join(q["options"][i] for i in q["answers"])),
                ("explanation", q["explanation"]),
            ]:
                for topic, pattern in RULES:
                    match = re.search(pattern, normal(text))
                    if match:
                        found = (topic, field + ": " + match.group())
                        break
                if found:
                    break
        if not found:
            pending.append(q)
            continue
        key, reason = found
        chapter, topic = TOPICS[key]
        q.setdefault("legacyTopic", q["topic"])
        q.update(chapter=chapter, topicKey=key, topic=topic)
        audit.append({"id": q["id"], "chapter": chapter, "topicKey": key, "topic": topic,
                      "question": q["text"], "basis": reason})
    out = ROOT / "tool/content_sources"
    (out / "library-pending.json").write_text(json.dumps(pending, ensure_ascii=False, indent=2), encoding="utf-8")
    with (out / "library-audit.csv").open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=["id", "chapter", "topicKey", "topic", "question", "basis"])
        writer.writeheader()
        writer.writerows(audit)
    print("Assigned:", len(audit), "Pending review:", len(pending))
    print(Counter(a["topicKey"] for a in audit))
    if pending:
        return
    data["chapters"] = [{"id": k, "title": v} for k, v in CHAPTERS.items()]
    data["libraryRevision"] = 1
    # Mixed sets remain mixed; never infer a question's chapter from its old exam.
    by_id = {q["id"]: q for q in data["questions"]}
    mixed_originals = sorted(
        [e for e in data["exams"] if e.get("originalTitle", e["title"]).startswith("Chapter")
         and len({by_id[i]["chapter"] for i in e["questionIds"]}) != 1],
        key=lambda e: re.sub(r"\d+", lambda m: m[0].zfill(6), e.get("originalTitle", e["title"])),
    )
    mixed_numbers = {e["id"]: n + 1 for n, e in enumerate(mixed_originals)}
    pure_numbers = {}
    for chapter in CHAPTERS:
        pure = sorted(
            [e for e in data["exams"] if e.get("originalTitle", e["title"]).startswith("Chapter")
             and {by_id[i]["chapter"] for i in e["questionIds"]} == {chapter}],
            key=lambda e: re.sub(r"\d+", lambda m: m[0].zfill(6), e.get("originalTitle", e["title"])),
        )
        pure_numbers.update({e["id"]: n + 1 for n, e in enumerate(pure)})
    changed_sets = 0
    for e in data["exams"]:
        e.setdefault("originalTitle", e["title"])
        e.setdefault("originalTopic", e["topic"])
        chapters = {by_id[i]["chapter"] for i in e["questionIds"]}
        e["chapter"] = next(iter(chapters)) if len(chapters) == 1 else 0
        if e["originalTitle"].startswith("Chapter") and e["chapter"] == 0:
            e["title"] = "Mixed chapter review " + str(mixed_numbers[e["id"]])
            changed_sets += 1
        if e["id"] in pure_numbers:
            e["title"] = f'Chapter {e["chapter"]} test {pure_numbers[e["id"]]}'
        e["topic"] = CHAPTERS[e["chapter"]] if e["chapter"] else "Mixed questions"
    SOURCE.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print("Reindexed all questions. Mixed chapter-labelled sets corrected:", changed_sets)


if __name__ == "__main__":
    main()
