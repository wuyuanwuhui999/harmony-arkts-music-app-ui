import * as colors from '../theme/color';
import * as size from '../theme/size';
import router from '@ohos.router';
import {
  ChatModelInterface,
  ChatInterface,
  ChatSessionInterface,
  ChatHistoryInterface,
  ChatParamsInterface,
  MusicInterface,
  MusicStorageInterface,
  UserDataInterface,
} from '../interface';
import { getModelListService, getChatSessionListService, getChatHistoryDetailService } from '../service/Index';
import { PositionEnum } from '../common/enum';
import AvaterComponent from "../components/AvaterComponent";
import MusicAvaterComponent from '../components/MusicAvaterComponent';
import MarkdownRenderer from '../components/MarkdownRenderer';
import { HOST, MUSIC_STORAGE, PAGE_SIZE, USER_DATA } from '../common/constant';
import { formatTimeAgo, generateSecureID, formatTime, useAppStorage, usePlayerRouter} from "../utils/common";
import { display, promptAction } from '@kit.ArkUI';
import http from '@ohos.net.http';
import util from '@ohos.util';
import api from '../api';
import preference from '../utils/PreferenceModel';
import OptionDialogComponent from '../components/OptionDialogComponent';
import DialogComponent from "../components/DialogComponent";
import BottomDialogComponent from "../components/BottomDialogComponent";
// import MarkdownRenderer from "../components/MarkdownRenderer";
@Entry
@Component
export default struct ChatPage {
  @State modelList: Array<ChatModelInterface> = []
  @State activeModelName: string = "";
  @State activeModelId: string = "";
  @State prompt: string = "请你自我介绍一下"; // 提示词
  @State chatId: string = "";
  @State loading: boolean = false;
  @State showMenu: boolean = false;
  @State pageNum: number = 1;
  @State total: number = 0;
  @State chatSessionList: Array<ChatSessionInterface> = [];
  @State token: string = "";
  @State showHistory:boolean = false;
  private scroller: Scroller = new Scroller()
  @State chatList: Array<ChatInterface> = [
    {
      responseContent: "你好，我是智能音乐助手小吴同学，请问有什么可以帮助您？",
      position: PositionEnum.LEFT,
    }
  ];
  @State thinkContent: string = "";
  @State responseContent: string = "";
  @State streamMusicList: Array<MusicInterface> = []; // 流式返回里 <music> 标签解析出的音乐列表
  @State showMyDoc:boolean = false;
  @State showThink:boolean = false;
  @State type:string = "";
  @State language:string = "zh";
  @StorageLink(USER_DATA) userData: UserDataInterface = {} as UserDataInterface;
  @StorageLink(MUSIC_STORAGE) musicStorage: MusicStorageInterface = useAppStorage()
  private message: string = "";
  private dialogController: CustomDialogController | null = null
  private httpRequest: http.HttpRequest | null = null; // 流式对话请求
  private decoder: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true }); // 流式分片解码

  @Styles
  blockStyle(){
    .backgroundColor(colors.white)
    .borderRadius(size.middleBorderRaduis)
    .padding(size.middleGap)
    .width('100%')
    .margin({ top: size.middleGap })
  }

  async aboutToAppear() {
    getModelListService().then((res) => {
      this.modelList = res.data;
      this.activeModelName = res.data[0].modelName;
      this.activeModelId = res.data[0].id;
    })
  }

  aboutToDisappear() {
    this.httpRequest?.destroy();
    this.httpRequest = null;
  }

  /**
   * @description: 获取会话列表（每个会话一条，按最后对话时间倒序，分页；total 为会话数）
   * @date: 2026-12-29 23:30
   * @author wuwenqiang
   */
  useChatSessionList() {
    getChatSessionListService(this.pageNum, PAGE_SIZE).then((res) => {
      this.total = res.total;
      res.data.forEach((item: ChatSessionInterface) => {
        item.timeAgo = formatTimeAgo(item.lastTime); // 最后对话时间换成相对时间
        this.chatSessionList.push(item);
      })
    })
  }

  /**
   * @description: 点击会话条目，拉取该会话的多轮对话并显示在会话框中
   * @date: 2026-12-29 23:35
   * @author wuwenqiang
   */
  useChatHistoryDetail(chatId: string) {
    getChatHistoryDetailService(chatId, 1, 100).then((res) => {
      this.showHistory = false;
      this.chatId = chatId;
      const chatList: Array<ChatInterface> = [];
      res.data.forEach((item: ChatHistoryInterface) => {
        chatList.push({ text: item.prompt, position: PositionEnum.RIGHT });
        const content = item.content ?? '';
        const rawResponse = this.useResponseContent(content);
        const musicList = this.useSplitMusic(rawResponse); // <music> 标签里的音乐列表
        chatList.push({
          thinkContent: this.useThinkContent(content),
          responseContent: this.useTextContent(rawResponse), // 正文去掉 <music> 标签
          musicList: musicList.length > 0 ? musicList : undefined,
          position: PositionEnum.LEFT
        });
      });
      this.chatList = chatList;
    })
  }

  /**
   * @description: 从历史回复中拆出 <think> 思考内容
   * @date: 2026-12-29 23:40
   * @author wuwenqiang
   */
  useThinkContent(content: string): string {
    if (!content || !content.startsWith('<think>')) {
      return '';
    }
    const thinkEnd = content.indexOf('</think>');
    return thinkEnd >= 0 ? content.slice(7, thinkEnd) : content.slice(7);
  }

  /**
   * @description: 从历史回复中拆出正文内容
   * @date: 2026-12-29 23:40
   * @author wuwenqiang
   */
  useResponseContent(content: string): string {
    if (!content) {
      return '';
    }
    if (!content.startsWith('<think>')) {
      return content;
    }
    const thinkEnd = content.indexOf('</think>');
    return thinkEnd >= 0 ? content.slice(thinkEnd + 8) : '';
  }

  /**
   * @description: 解析回复里 <music></music> 标签中的 json，转成音乐对象列表（没有或格式错误返回空数组）
   * @date: 2026-12-30 10:20
   * @author wuwenqiang
   */
  useSplitMusic(content: string): Array<MusicInterface> {
    if (!content) {
      return [];
    }
    const musicStart = content.indexOf('<music>');
    const musicEnd = content.indexOf('</music>');
    if (musicStart < 0 || musicEnd < 0 || musicEnd < musicStart) {
      return [];
    }
    const musicJson = content.slice(musicStart + 7, musicEnd).trim();
    if (!musicJson) {
      return [];
    }
    try {
      const musicList: Array<MusicInterface> = JSON.parse(musicJson) as Array<MusicInterface>;
      return Array.isArray(musicList) ? musicList : [];
    } catch (e) {
      console.error(`解析 music 标签失败: ${JSON.stringify(e)}`);
      return [];
    }
  }

  /**
   * @description: 回复正文去掉 <music></music> 标签（标签内容由音乐卡片展示，不在正文里显示）
   * @date: 2026-12-30 10:25
   * @author wuwenqiang
   */
  useTextContent(content: string): string {
    if (!content) {
      return '';
    }
    const musicStart = content.indexOf('<music>');
    if (musicStart < 0) {
      return content;
    }
    return content.slice(0, musicStart).trim();
  }

  /**
   * @description: 播放音乐卡片里的歌曲：把这些歌曲加入播放列表，跳转播放页播放当前歌曲
   * @date: 2026-12-30 10:30
   * @author wuwenqiang
   */
  usePlayChatMusic(musicList: Array<MusicInterface>, index: number) {
    if (!musicList || musicList.length === 0) {
      return;
    }
    const musicModel = musicList[index];
    // 同一个音乐卡片用同一个播放列表名称，不同卡片区分开，避免切卡片时列表不更新
    const classifyName = `智能助手-${musicList[0]?.id ?? ''}`;
    usePlayerRouter(this.musicStorage, musicList, musicModel, classifyName, index);
  }

  onSend = async () => {
    if (this.prompt.trim() === "") {
      promptAction.showToast({
        message: "请输入要问的问题",
        duration: 2000,
        bottom: px2vp(display.getDefaultDisplaySync().height) / 2
      })
    } else {
      if (!this.token) {
        this.token = await preference.getToken() as string;
      }
      if (!this.activeModelId) {
        promptAction.showToast({
          message: "模型加载中，请稍后再试",
          duration: 2000,
          bottom: px2vp(display.getDefaultDisplaySync().height) / 2
        })
        return;
      }
      this.chatId = this.chatId || generateSecureID();
      const payload: ChatParamsInterface = {
        modelId: this.activeModelId, // 模型id（getModelList 返回的 id）
        chatId: this.chatId, // 替换为实际聊天ID
        prompt: this.prompt.trim(),
        showThink: this.showThink
      };
      this.chatList.push({
        text: this.prompt.trim(),
        position: PositionEnum.RIGHT,
      });

      this.prompt = "";
      this.useChatStream(payload);
    }
  }

  /**
   * @description: 发送对话请求（HTTP 流式，POST /service/agent/chat，返回纯文本流，结尾带 [completed]）
   * @date: 2026-12-26 10:20
   * @author wuwenqiang
   */
  useChatStream(payload: ChatParamsInterface) {
    this.message = "";
    this.thinkContent = "";
    this.responseContent = "";
    this.streamMusicList = [];
    this.loading = true;
    // 上一次请求还没结束时先销毁，避免旧回调串到新消息上
    this.httpRequest?.destroy();
    const httpRequest = http.createHttp();
    this.httpRequest = httpRequest;
    // 流式返回：分片回调，逐片解码（stream:true 处理分片把一个汉字截断的情况）
    httpRequest.on('dataReceive', (data: ArrayBuffer) => {
      if (!data || data.byteLength === 0) {
        return;
      }
      this.useStreamMessage(this.decoder.decodeToString(new Uint8Array(data), { stream: true }));
      this.scroller.scrollEdge(Edge.Bottom);
    });
    // 流结束：收到 [completed] 后这里还会再触发一次，useFinishChat 内部做了幂等判断
    httpRequest.on('dataEnd', () => {
      this.useFinishChat();
      httpRequest.destroy();
      if (this.httpRequest === httpRequest) {
        this.httpRequest = null;
      }
    });
    httpRequest.requestInStream(`${HOST}${api.chatStream}`, {
      method: http.RequestMethod.POST,
      header: {
        'Content-Type': 'application/json',
        'Authorization': this.token.startsWith('Bearer ') ? this.token : `Bearer ${this.token}`
      },
      extraData: JSON.stringify(payload),
      connectTimeout: 30000,
      readTimeout: 300000
    }).then((code: number) => {
      if (code !== 200) {
        this.useFinishChat();
        promptAction.showToast({ message: `对话请求失败，状态码：${code}`, duration: 2000 });
      }
    }).catch((err: Error) => {
      this.useFinishChat();
      promptAction.showToast({ message: `对话请求错误：${JSON.stringify(err)}`, duration: 2000 });
    });
  }

  /**
   * @description: 处理流式返回的分片：累积后整段解析，避免 [completed]、<think> 标记被分片截断
   * @date: 2026-12-26 10:25
   * @author wuwenqiang
   */
  useStreamMessage(chunk: string) {
    if (!chunk) {
      return;
    }
    this.message += chunk;
    let content = this.message;
    let completed = false;
    const completedIndex = content.indexOf('[completed]');
    if (completedIndex >= 0) {
      completed = true;
      content = content.slice(0, completedIndex);
    }
    // 思考过程在 <think>...</think> 内，其余是回答正文
    let rawResponse = "";
    if (content.startsWith('<think>')) {
      const thinkEnd = content.indexOf('</think>');
      if (thinkEnd >= 0) {
        this.thinkContent = content.slice(7, thinkEnd);
        rawResponse = content.slice(thinkEnd + 8);
      } else {
        this.thinkContent = content.slice(7);
        rawResponse = "";
      }
    } else {
      this.thinkContent = "";
      rawResponse = content;
    }
    // <music> 标签里是音乐列表 json：解析成音乐列表，正文不显示标签内容
    this.streamMusicList = this.useSplitMusic(rawResponse);
    this.responseContent = this.useTextContent(rawResponse);
    if (completed) { // 收到结束标记，本次对话完成
      this.useFinishChat();
    }
  }

  /**
   * @description: 结束本次对话并把内容加入消息列表（幂等，重复调用不会重复追加）
   * @date: 2026-12-26 10:30
   * @author wuwenqiang
   */
  useFinishChat() {
    if (!this.loading) {
      return;
    }
    this.loading = false;
    if (this.responseContent || this.thinkContent || this.streamMusicList.length > 0) {
      this.chatList.push({
        responseContent: this.responseContent,
        thinkContent: this.thinkContent,
        musicList: this.streamMusicList.length > 0 ? this.streamMusicList : undefined, // 音乐卡片数据
        position: PositionEnum.LEFT,
      });
    }
    this.message = "";
    this.thinkContent = this.responseContent = "";
    this.streamMusicList = [];
  }

  /**
   * @description: 音乐卡片（音乐图片、歌手-歌曲名称、播放按钮），点击播放按钮加入播放列表并跳转播放页
   * @date: 2026-12-30 10:35
   * @author wuwenqiang
   */
  @Builder
  musicCardBuilder(musicList: Array<MusicInterface>) {
    Column({ space: size.smallGap }) {
      ForEach(musicList, (music: MusicInterface, index: number) => {
        Row({ space: size.smallGap }) {
          MusicAvaterComponent({
            avater: music.cover?.toString(),
            title: music.songName ? music.songName[0] : '',
            dimension: Number(size.smallAvater),
            type: 'music'
          })
          Text(`${music.authorName}-${music.songName}`)
            .fontSize(size.middleFont)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Image($r('app.media.icon_music_play'))
            .width(size.smallIcon)
            .height(size.smallIcon)
            .opacity(size.opacity)
            .onClick(() => {
              this.usePlayChatMusic(musicList, index);
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }, (music: MusicInterface) => music.id.toString())
    }
    .width('100%')
    .padding(size.smallGap)
    .margin({ top: size.smallGap })
    .borderRadius(size.smallBorderRaduis)
    .backgroundColor(colors.pageBackground)
  }

  // popup构造器定义弹框内容
  @Builder
  popupBuilder() {
    Column() {
      Text("历史记录").height(size.popupMenuHeight).onClick(()=>{
        this.showMenu = false;
        this.showHistory = true;
        this.chatSessionList = [];
        this.pageNum = 1;
        this.total = 0;
        this.useChatSessionList();
      })
      Divider().height(1).color(colors.borderColor)
      Text("切换模型").height(size.popupMenuHeight).onClick(this.onTabModel)
    }
    .width(size.popupMenuWidth)
  }

  onTabModel=()=>{
    this.dialogController = new CustomDialogController({
      customStyle: true,
      builder: OptionDialogComponent({
        cancel: (): void => this.onCancel(),
        confirm: (value): void => this.onConfirm(value),
        options: this.modelList.map((item)=>item.modelName),
      }),
      alignment: DialogAlignment.Bottom,
    });
    this.dialogController.open(); // 打开模型选择对话框
  }

  /**
   * @description: 修改用户信息
   * @date: 2024-01-10 23:01
   * @author wuwenqiang
   */
  onConfirm(value: string) {
    this.activeModelName = value;
    const model = this.modelList.find((item: ChatModelInterface) => item.modelName === value);
    if (model) {
      this.activeModelId = model.id; // 切换模型时同步模型id
    }
    this.dialogController?.close(); // 选完关闭对话框
  }

  onCancel(){
    this.dialogController?.close()
  }

  build() {
    Stack() {
      if (this.showHistory) {
        Row() {
          Scroll() {
            Column({ space: size.middleGap }) {
              ForEach(this.chatSessionList, (item: ChatSessionInterface) => {
                Column({ space: size.miniGap }) {
                  Text(item.title)
                    .maxLines(1)// 限制最大行数为1
                    .textOverflow({ overflow: TextOverflow.Ellipsis })// 溢出时显示省略号
                    .width('100%') // 必须设置宽度（或固定宽度）触发溢出判断
                    .onClick(() => {
                      this.useChatHistoryDetail(item.chatId); // 点击会话条目，显示该会话的多轮对话
                    })
                  Text(item.timeAgo ?? formatTimeAgo(item.lastTime)).fontColor(colors.gray)
                }.alignItems(HorizontalAlign.Start)
              }, (item: ChatSessionInterface) => item.chatId)
            }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Start)
          }
          .onScrollEdge((side: Edge) => {
            if (this.total > this.pageNum * PAGE_SIZE) {
              this.pageNum++;
              this.useChatSessionList();
            }
          })
          .align(Alignment.TopStart)
          .padding(size.middleGap)
          .width("70%")
          .backgroundColor(colors.white)
          .height("100%")

          Row()
            .height("100%")
            .layoutWeight(1)
            .backgroundColor(colors.black)
            .opacity(0.5)
            .onClick(() => {
              this.showHistory = false
            })
        }
        .height("100%")
        .width("100%")
        .zIndex(1)
      }
      Column() {
        Row() {
          Image($r('app.media.icon_back'))
            .width(size.smallIcon)
            .height(size.smallIcon)
            .opacity(size.opacity)
            .onClick(() => {
              router.back();
            })
          Row() {
            Row({ space: size.smallGap }) {
              Text('当前接入模型：')
                .maxLines(1)
              Text(this.activeModelName)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              this.onTabModel(); // 点击模型名称弹出模型选择对话框
            })
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          Image($r('app.media.icon_menu'))
            .width(size.smallIcon)
            .height(size.smallIcon)
            .opacity(size.opacity)
            .onClick(() => {
              this.showMenu = true;
            })
            .bindPopup(this.showMenu, {
              builder: this.popupBuilder, // 气泡的内容
              placement: Placement.Bottom, // 气泡的弹出位置
              popupColor: colors.gray // 气泡的背景色
            })
        }
        .alignItems(VerticalAlign.Center)
        .padding(size.middleGap)
        .backgroundColor(colors.white)

        Scroll(this.scroller) {
          Column({ space: size.middleGap }) {
            ForEach(this.chatList, (item: ChatInterface, index: number) => {
              if (item.position == PositionEnum.LEFT) {
                if (item.thinkContent || item.responseContent) {
                  Row() {
                    Image($r("app.media.icon_ai"))
                      .width(size.middleIcon)
                      .height(size.middleIcon)
                      .margin({ right: size.smallIcon })
                    Row() {
                      Image($r("app.media.icon_triangle"))
                        .width(size.smallIcon)
                        .height(size.smallIcon)
                        .alignSelf(ItemAlign.Start)
                        .position({ x: -size.smallIcon / 1.5, y: size.smallIcon / 2 })
                      Row() {
                        Row(){
                          Column(){
                            if (item.thinkContent) {
                              Text(item.thinkContent?.replace(/^(<think>)|(<\/think>)$/g, ""))
                                .fontColor(colors.gray)
                            }
                            if (item.responseContent) {
                              MarkdownRenderer({ markdownText: item.responseContent }) // md 格式渲染
                            }
                            if (item.musicList && item.musicList.length > 0) {
                              this.musicCardBuilder(item.musicList) // 音乐卡片
                            }
                          }.alignItems(HorizontalAlign.Start)
                        }
                        .justifyContent(FlexAlign.Start)
                        .backgroundColor(colors.white)
                        .borderRadius(size.middleBorderRaduis)
                        .padding(size.middleGap)
                      }.layoutWeight(1)
                    }.layoutWeight(1)
                  }
                  .width("100%")
                  .alignItems(VerticalAlign.Top)
                  .justifyContent(FlexAlign.Start)
                }
              } else {
                Row() {
                  Row() {
                    Text(item.text)
                      .backgroundColor(colors.white)
                      .borderRadius(size.middleBorderRaduis)
                      .padding(size.middleGap)
                    Image($r("app.media.icon_triangle"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                      .alignSelf(ItemAlign.Start)
                      .rotate({ angle: 180 })
                      .position({ right: -size.smallIcon / 1.5, top: size.smallIcon / 2 })
                  }.layoutWeight(1).justifyContent(FlexAlign.End)

                  AvaterComponent({ dimensions: size.middleIcon,avater:this.userData.avater }).margin({ left: size.smallIcon })
                }
                .width("100%")
              }
            })
            if (this.loading) {
              Row() {
                Image($r("app.media.icon_ai"))
                  .width(size.middleIcon)
                  .height(size.middleIcon)
                  .margin({ right: size.smallIcon })
                Row() {
                  Image($r("app.media.icon_triangle"))
                    .width(size.smallIcon)
                    .height(size.smallIcon)
                    .alignSelf(ItemAlign.Start)
                    .position({ x: -size.smallIcon / 1.5, y: size.smallIcon / 2 })
                  Column() {
                    if (!this.thinkContent && !this.responseContent) {
                      Text("正在思考中").fontColor(colors.gray)
                    } else {
                      if (this.thinkContent) {
                        Text(this.thinkContent.replace(/^(<think>)[\s\s\n]?|(<\/think>[\s\S\n]?)$/gi, ""))
                          .fontColor(colors.gray)
                      }
                      if (this.responseContent) {
                        MarkdownRenderer({ markdownText: this.responseContent })
                      }
                      if (this.streamMusicList.length > 0) {
                        this.musicCardBuilder(this.streamMusicList)
                      }
                    }
                  }
                }.backgroundColor(colors.white)
                .borderRadius(size.middleBorderRaduis)
                .padding(size.middleGap)
                .layoutWeight(1)
              }
              .width("100%")
              .alignItems(VerticalAlign.Top)
            }
          }
          .width("100%")
          .justifyContent(FlexAlign.Start)
          .alignItems(HorizontalAlign.Start)
        }
        .padding(size.middleGap)
        .align(Alignment.Top)
        .scrollable(ScrollDirection.Vertical)
        .layoutWeight(1)
        Row({space:size.middleGap}){
          Text("深度思考")
            .fontColor(this.showThink ? colors.primary :colors.gray)
            .borderRadius(size.inputHeight)
            .border({
              width:1,
              color:this.showThink ? colors.primary :colors.gray,
              style:BorderStyle.Solid
            })
            .padding({
              top:size.smallGap,
              bottom:size.smallGap,
              left:size.middleGap,
              right:size.middleGap
            })
            .backgroundColor(colors.white)
            .onClick(()=>{
              this.showThink = !this.showThink
            })
          Row({space:size.smallGap}){
            Text(this.language == "zh" ? "中文" : "En")
            Image($r('app.media.icon_switch')).width(size.smallIcon).height(size.smallGap)
          }
          .padding(size.smallGap)
          .onClick(()=>{
            this.language = this.language == "zh" ? "en" : "zh";
          })
          .borderRadius(size.inputHeight)
          .border({
            width:1,
            color: colors.black,
            style:BorderStyle.Solid
          })
        }
        .width('100%')
        .backgroundColor(colors.pageBackground)
        .padding(size.middleGap)
        .justifyContent(FlexAlign.Start)
        Row({ space: size.middleGap }) {
          Image($r("app.media.icon_chat"))
            .opacity(size.opacity)
            .width(size.middleIcon)
            .height(size.middleIcon)
            .onClick(() => {
              this.chatId = "";
            })
          Row() {
            TextInput({
              text: this.prompt,
              placeholder: "有问题，尽管问"
            })
              .height(size.middleAvater)
              .layoutWeight(1)
              .backgroundColor(Color.Transparent)
              .onChange((value) => {
                this.prompt = value.trim();
              })

            if (this.prompt) {
              Image($r('app.media.icon_clear'))
                .width(size.smallIcon)
                .height(size.smallIcon)
                .onClick(() => {
                  this.prompt = '';
                })
                .margin({ right: size.middleGap })
                .onClick(() => {
                  this.prompt = '';
                })
            }
          }
          .borderRadius(size.middleAvater)
          .backgroundColor(colors.pageBackground)
          .layoutWeight(1)

          Row() {
            if (this.loading) {
              Row()
                .height(size.smallIcon)
                .width(size.smallIcon)
                .backgroundColor(colors.gray)
                .borderRadius(size.smallBorderRaduis / 2)
            } else {
              Image($r("app.media.icon_send"))
                .opacity(size.opacity)
                .width(size.middleIcon)
                .height(size.middleIcon)
                .onClick(this.onSend)
            }

          }
          .width(size.middleAvater)
          .height(size.middleAvater)
          .borderRadius(size.middleAvater)
          .backgroundColor(colors.pageBackground)
          .alignItems(VerticalAlign.Center)
          .justifyContent(FlexAlign.Center)
        }
        .backgroundColor(colors.white)
        .padding(size.middleGap)
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(colors.pageBackground)

    }.width("100%").height("100%")
  }
}