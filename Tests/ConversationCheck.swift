import Foundation
@main struct ConversationCheck {
 static func main() throws {
    func check(_ s:String,_ lines:[String],_ layout:OCRPage?=nil){
        let actual=Dialogue.parse(s,discord:true,layout:layout)?.bodies ?? []
        if actual != lines { print("FAIL",s,actual,lines);exit(1)}
    }
    check("Nova 8:30 PM\nbrb\nRin 8:31 PM\n알겠어",["brb","알겠어"])
    let d=Dialogue.parse("Nova 8:30 PM\nbrb\nRin 8:31 PM\n알겠어",discord:true)!
    precondition(d.direction(preferred:.ja)==(.en,.ko) && d.ids==[1,2])
    check("Name — Today at 8:00 PM\nMeet me at 9:30 PM\nbrb",["Meet me at 9:30 PM","brb"])
    check("A 오늘 오후 7:00\nI was going to ask\nAlex to join us on Discord.\nB 7:01 PM\nno",["I was going to ask Alex to join us on Discord.","no"])
    check("I wanted to\n\nplay on Steam",["I wanted to","play on Steam"])
    check("A: I wanted to\nB: join you",["I wanted to","join you"])
    check("明日は友達と一緒に\nMinecraftをやろう！",["明日は友達と一緒にMinecraftをやろう！"])
    check("어제 친구하고\n같이 놀았어",["어제 친구하고 같이 놀았어"])
    let text="Come over here\nbefore it gets dark"
    check(text,["Come over here before it gets dark"],OCRPage(text:text,wrapped:[1]))
    check(text,["Come over here","before it gets dark"],OCRPage(text:text,separated:[1]))
    check("I wanted to\nbrb",["I wanted to","brb"])
    check("Good night!\nsee you",["Good night!","see you"])
    let examples=[("了解！","알겠어!"),("それなｗ","내 말이ㅋㅋ"),("gg ㅋㅋ","수고했어ㅋㅋ"),("gg wp!!","다들 잘했어, 수고했어!!"),("my bad 😂","내 실수야 😂"),("brb!","잠깐 갔다 올게!"),("tysm!!","진짜 고마워!!"),("ggwpㅋㅋ","다들 잘했어, 수고했어ㅋㅋ")]
    for (src,dest) in examples {
        let (lang,target)=ChatPlan.direction(src,preferred:.ja)
        guard target == .ko, LocalChat.line(src,source:lang,target:target,style:.casual)==dest else{print("FAIL tone",src,lang,target);exit(2)}
    }
    precondition(ChatPlan.direction("baron ㄱㄱ",preferred:.ja)==(.ko,.ja))
    precondition(LocalChat.line("baron ㄱㄱ",source:.ko,target:.en,style:.casual)==nil)
    precondition(LocalChat.line("baron ㄱㄱ",source:.ko,target:.en,style:.game)=="baron now")
    precondition(LocalChat.line("new",source:.en,target:.ko,style:.casual)==nil)
    precondition(LocalChat.prepare("U coming rn?",source:.en,target:.ko,style:.casual)=="U coming right now?")
    precondition(ChatPlan.direction("Steam에서 같이 Minecraft 할래?",preferred:.ja)==(.ko,.ja))
    precondition(LocalChat.invitation("Steam에서 같이 Minecraft 할래?",source:.ko,target:.ja,style:.casual,extra:[])=="Steamで一緒にMinecraftやらない？")
    precondition(LocalChat.invitation("Discord에서 같이 Elden Ring 하자!",source:.ko,target:.en,style:.casual,extra:[])=="Let's play Elden Ring together on Discord!")
    precondition(LocalChat.invitation("Steamで一緒にMinecraftをやろう！",source:.ja,target:.ko,style:.casual,extra:[])=="Steam에서 같이 Minecraft 하자!")
    let spelling=Names.Spelling.standard
    precondition(spelling.repair("CLaude Sonnet 5.6과 OpenAl")=="Claude Sonnet 5.6과 OpenAI")
    precondition(spelling.repair("OpenAlでCLaudeを使う")=="OpenAIでClaudeを使う")
    for untouched in ["@CLaude","https://example.org/CLaude","someone@CLaude.com","#OpenAl","CLaudeTools","CLAUDE","line","Line","openai","This is a test","M1necraft42"] {
        precondition(spelling.repair(untouched)==untouched)
    }
    let custom=Names.Spelling(extra:["SkyWolf","IIlya","Illya"])
    precondition(custom.repair("SkyWoIfとIlIya")=="SkyWolfとIlIya")
    let jp=Names("さくらさん、DiscordでAlexと田中さんに会った。")
    precondition(jp.originals==["さくら","Discord","Alex","田中"] && jp.restore(jp.masked)=="さくらさん、DiscordでAlexと田中さんに会った。")
    let orig="Tell Alex to join @sky_42 on Discord."
    let n=Names(orig)
    print("Masked",n.masked)
    precondition(n.restore(n.masked)==orig && n.originals.contains("Alex") && n.originals.contains("@sky_42") && n.originals.contains("Discord"))
    let p=Names("기린별이랑 Steam에서 Minecraft 하자",extra:["기린별"])
    precondition(p.restore("QZ2XQ on QZ1XQ with QZ0XQ")=="Minecraft on Steam with 기린별")
    precondition(p.restore("oops")==nil)
    precondition(Names("Steamboat").masked=="Steamboat")
    print("PASS wrapping, breaks, tone, multilingual direction and name preservation")
 }
}
