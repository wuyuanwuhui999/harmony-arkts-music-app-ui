import * as colors from '../theme/color';
import * as size from '../theme/size';
import router from '@ohos.router';
import { ChatModelInterface, MusicInterface, MusicItemParamsInterface, MusicStorageInterface } from '../interface/Index';
import TitleComponent from '../components/TitleComponent';
import { HOST, MUSIC_SEARCH, MUSIC_STORAGE } from '../common/constant';
import { LIKE_INNER_EVENT } from '../common/config';
import { deleteMusicLikeService, getModelListService, insertMusicLikeService, searchMusicService } from '../service/Index';
import { useAppStorage, useUpdateStorage } from '../utils/common';
import promptAction from '@ohos.promptAction';
import display from '@ohos.display';
import emitter from '@ohos.events.emitter';

@Entry
@Component
export default struct MusicSearchPage {
  @State searchKeyWord: string = '黄昏';
  @State loading: boolean = false;
  @State searching: boolean = false;
  @State musicItem: MusicInterface | null = null;
  @State searchRecordList: Array<string> = AppStorage.Get(MUSIC_SEARCH) || [];
  @State searchMusicList: Array<MusicInterface> = []; // 搜索结果
  @State total: number = 0;
  private pageNum: number = 1;
  private pageSize: number = 20;
  private loadingMore: boolean = false;
  @StorageLink(MUSIC_STORAGE) musicStorage: MusicStorageInterface = useAppStorage()
  @State searchMode: string = 'normal'; // 搜索模式：normal=普通搜索 smart=智能搜索
  @State modelList: Array<ChatModelInterface> = []; // 智能搜索可选模型列表
  @State selectModelIndex: number = 0; // 选中的模型下标
  @State showModePopup: boolean = false; // 是否显示搜索模式选择弹窗
  @State showModelPopup: boolean = false; // 是否显示模型列表选择弹窗

  @Styles
  blockStyle(){
    .backgroundColor(colors.white)
    .borderRadius(size.middleBorderRaduis)
    .padding(size.middleGap)
    .width('100%')
    .margin({ top: size.middleGap })
  }

  aboutToAppear() {
    const params = router.getParams() as MusicItemParamsInterface; // 获取传递过来的参数对象
    this.musicItem = params.musicItem; // 获取info属性的值
    this.useLikeEmitter();
  }

  useLikeEmitter() {
    emitter.on(LIKE_INNER_EVENT, (data: emitter.EventData) => {
      const musicModel: MusicInterface = data.data as MusicInterface;
      const musicItem = this.searchMusicList.find(item => musicModel.id === item.id) as MusicInterface;
      musicItem.isLike = musicModel.isLike;
    });
  }

  /**
   * @description: 加载智能搜索可选模型列表（第一条作为默认模型）
   * @date: 2026-12-19 14:10
   * @author wuwenqiang
   */
  useGetModelList() {
    if (this.modelList.length > 0) {
      return;
    }
    getModelListService().then((res) => {
      this.modelList = res.data ?? [];
      this.selectModelIndex = 0; // 第一条作为默认模型
    }).catch((e: Error) => {
      console.error(`获取模型列表失败: ${JSON.stringify(e)}`);
    });
  }

  /**
   * @description: 切换搜索模式（切到智能搜索时加载模型列表）
   * @date: 2026-12-19 14:11
   * @author wuwenqiang
   */
  useSelectSearchMode(mode: string) {
    this.showModePopup = false;
    this.searchMode = mode;
    if (mode === 'smart') {
      this.useGetModelList();
    }
  }

  /**
   * @description: 选中模型
   * @date: 2026-12-19 14:12
   * @author wuwenqiang
   */
  useSelectModel(index: number) {
    this.selectModelIndex = index;
    this.showModelPopup = false;
  }

  /**
   * @description: 搜索模式标题
   * @date: 2026-12-19 14:13
   * @author wuwenqiang
   */
  useSearchModeTitle(): string {
    return this.searchMode === 'smart' ? '智能搜索' : '普通搜索';
  }

  /**
   * @description: 当前选中模型名称
   * @date: 2026-12-19 14:14
   * @author wuwenqiang
   */
  useModelName(): string {
    const model = this.modelList[this.selectModelIndex];
    return model ? model.modelName : '模型加载中';
  }

  /**
   * @description: 当前选中模型id（智能搜索传给 searchMusic 的 modelId）
   * @date: 2026-12-19 14:15
   * @author wuwenqiang
   */
  useModelId(): string {
    const model = this.modelList[this.selectModelIndex];
    return this.searchMode === 'smart' && model ? String(model.id) : '';
  }

  /**
   * @description: 搜索模式选择弹窗（普通搜索 / 智能搜索）
   * @date: 2026-12-19 14:16
   * @author wuwenqiang
   */
  @Builder
  searchModePopupBuilder() {
    Column() {
      Text('普通搜索')
        .fontSize(size.middleFont)
        .fontColor(this.searchMode === 'normal' ? colors.primary : colors.black)
        .padding(size.middleGap)
        .onClick(() => this.useSelectSearchMode('normal'))
      Divider().height(1).color(colors.borderColor)
      Text('智能搜索')
        .fontSize(size.middleFont)
        .fontColor(this.searchMode === 'smart' ? colors.primary : colors.black)
        .padding(size.middleGap)
        .onClick(() => this.useSelectSearchMode('smart'))
    }
    .backgroundColor(colors.white)
    .borderRadius(size.smallBorderRaduis)
  }

  /**
   * @description: 模型列表选择弹窗
   * @date: 2026-12-19 14:17
   * @author wuwenqiang
   */
  @Builder
  modelPopupBuilder() {
    Scroll() {
      Column() {
        ForEach(this.modelList, (item: ChatModelInterface, index: number) => {
          Text(item.modelName)
            .fontSize(size.middleFont)
            .fontColor(index === this.selectModelIndex ? colors.primary : colors.black)
            .padding(size.middleGap)
            .onClick(() => this.useSelectModel(index))
        }, (item: ChatModelInterface) => item.id.toString())
      }.backgroundColor(colors.white).borderRadius(size.smallBorderRaduis)
    }
    .constraintSize({ maxHeight: size.textareaHeight })
  }

  /**
   * @description: 音乐搜索
   * @date: 2024-07-06 09:04
   * @author wuwenqiang
   */
  useSearch = () => {
    if (this.loading) {
      return;
    }
    this.loading = true;
    this.searching = true;
    if (!this.searchKeyWord) {
      this.searchKeyWord = this.musicItem?.songName ?? "";
    }
    const index: number = this.searchRecordList.findIndex(item => item === this.searchKeyWord);
    index !== -1 && this.searchRecordList.splice(index, 1);
    this.searchRecordList.unshift(this.searchKeyWord)
    this.pageNum = 1;
    // 搜索记录写入缓存
    PersistentStorage.PersistProp<Array<string>>(MUSIC_SEARCH, this.searchRecordList);
    // 搜索
    searchMusicService(encodeURIComponent(this.searchKeyWord), this.pageNum, this.pageSize, this.searchMode, this.useModelId()).then((res) => {
      this.searchMusicList = res.data;
      this.total = res.total;
    }).finally(() => this.loading = false);
  }
  /**
   * @description: 加载更多
   * @date: 2024-07-06 09:04
   * @author wuwenqiang
   */
  useLoadMore = () => {
    if (this.total > this.pageNum * this.pageSize) {
      this.pageNum++;
      if (this.loadingMore) {
        return;
      }
      this.loadingMore = true;
      searchMusicService(encodeURIComponent(this.searchKeyWord), this.pageNum, this.pageSize, this.searchMode, this.useModelId()).then((res) => {
        this.searchMusicList.push(...res.data);
      }).finally(() => this.loadingMore = false);
    }
  }

  /**
   * @description: 加载更多
   * @date: 2024-07-07 18:14
   * @author wuwenqiang
   */
  usePlay(musicModel: MusicInterface, index: number) {
    if (this.musicStorage.musicList.length == 0) {
      this.musicStorage.playIndex = index;
      this.musicStorage.musicList.push(...this.searchMusicList);
      this.musicStorage.playList.push(...this.searchMusicList);
      this.musicStorage.recordList.push(...this.musicStorage.playList.splice(index, 1));
      this.musicStorage.musicItem = musicModel;
      useUpdateStorage(this.musicStorage);
    } else if (musicModel.id !== this.musicStorage?.musicItem?.id) {
      this.musicStorage.musicList.splice(this.musicStorage.playIndex, 0, musicModel)
      this.musicStorage.musicItem = musicModel;
      useUpdateStorage(this.musicStorage);
    }
    router.pushUrl({
      url: 'pages/MusicPlayerPage', // 目标url
    });
  }

  /**
   * @description: 添加点赞或取消点赞
   * @date: 2024-07-07 18:50
   * @author wuwenqiang
   */
  useLike = (musicModel: MusicInterface, index: number) => {
    if (this.loading) {
      return;
    }
    this.loading = true;
    if (musicModel.isLike === 1) {
      deleteMusicLikeService(musicModel.id).then((res) => {
        if (res.data > 0) {
          musicModel.isLike = 0;
          this.searchMusicList.splice(index, 1, JSON.parse(JSON.stringify(musicModel)));
          useUpdateStorage(this.musicStorage);
          promptAction.showToast({
            message: "取消点赞成功",
            duration: 2000,
            bottom: px2vp(display.getDefaultDisplaySync().height) / 2
          });
          emitter.emit(LIKE_INNER_EVENT, { data: musicModel })
        }
      }).finally(() => this.loading = false)
    } else {
      insertMusicLikeService(musicModel.id).then(res => {
        if (res.data > 0) {
          musicModel.isLike = 1;
          this.searchMusicList.splice(index, 1, JSON.parse(JSON.stringify(musicModel)));
          useUpdateStorage(this.musicStorage);
          promptAction.showToast({
            message: "添加收藏成功",
            duration: 2000,
            bottom: px2vp(display.getDefaultDisplaySync().height) / 2
          });
          emitter.emit(LIKE_INNER_EVENT, { data: musicModel })
        }
      }).finally(() => this.loading = false)
    }
  }

  /**
   * @description: 点击搜索记录
   * @date: 2024-07-09 22:05
   * @author wuwenqiang
   */
  useLabelSearch(item: string) {
    this.searchKeyWord = item;
    this.useSearch();
  }

  aboutToDisappear() {
    emitter.off(LIKE_INNER_EVENT.eventId); // 移除监听点赞事件
  }

  build() {
    Column() {
      // 标题栏：返回 + 搜索模式（普通搜索/智能搜索），智能搜索时再显示「｜ 模型名称」
      Row() {
        Image($r('app.media.icon_back'))
          .width(size.smallIcon)
          .height(size.smallIcon)
          .opacity(size.opacity)
          .onClick(() => {
            router.back();
          })

        Row() {
          // 搜索模式：点击弹出 普通搜索 / 智能搜索
          Row({ space: size.smallGap }) {
            Text(this.useSearchModeTitle()).fontSize(size.middleFont).fontColor(colors.black)
            Image($r('app.media.icon_down'))
              .width(size.smallIcon * 0.7)
              .height(size.smallIcon * 0.7)
              .opacity(size.opacity)
          }
          .onClick(() => {
            this.showModePopup = true;
          })
          .bindPopup(this.showModePopup, {
            builder: this.searchModePopupBuilder,
            placement: Placement.Bottom,
            popupColor: colors.white,
            onStateChange: (e) => {
              if (!e.isVisible) {
                this.showModePopup = false;
              }
            }
          })

          if (this.searchMode === 'smart') {
            Text('｜').fontSize(size.middleFont).fontColor(colors.gray)

            // 模型名称：点击弹出模型列表
            Row({ space: size.smallGap }) {
              Text(this.useModelName())
                .fontSize(size.middleFont)
                .fontColor(colors.gray)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (this.showModelPopup) {
                // 展开模型列表时：向右的箭头顺时针旋转 90 度
                Image($r('app.media.icon_arrow'))
                  .width(size.smallIcon * 0.7)
                  .height(size.smallIcon * 0.7)
                  .rotate({ angle: 90 })
              } else {
                Image($r('app.media.icon_down'))
                  .width(size.smallIcon * 0.7)
                  .height(size.smallIcon * 0.7)
                  .opacity(size.opacity)
              }
            }
            .onClick(() => {
              this.showModelPopup = true;
            })
            .bindPopup(this.showModelPopup, {
              builder: this.modelPopupBuilder,
              placement: Placement.Bottom,
              popupColor: colors.white,
              onStateChange: (e) => {
                if (!e.isVisible) {
                  this.showModelPopup = false;
                }
              }
            })
          }
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)

        // 右侧占位，保证标题居中
        Image($r('app.media.icon_back'))
          .width(size.smallIcon)
          .height(size.smallIcon)
          .visibility(Visibility.Hidden)
      }
      .width('100%')
      .padding(size.middleGap)
      .backgroundColor(colors.white)
      .alignItems(VerticalAlign.Center)

      Column() {
        Row({ space: size.middleGap }) {
        Row() {
          TextInput({
            text: this.searchKeyWord,
            placeholder: this.musicItem ? `${this.musicItem.authorName} - ${this.musicItem.songName}` : '请输入歌曲名或者歌手'
          })
            .height(size.middleAvater)
            .layoutWeight(1)
            .backgroundColor(Color.Transparent)
            .onChange((value) => {
              this.searchKeyWord = value.trim();
            })

          if (this.searchKeyWord) {
            Image($r('app.media.icon_clear'))
              .width(size.smallIcon)
              .height(size.smallIcon)
              .onClick(() => {
                this.searchKeyWord = '';
              })
              .margin({ right: size.middleGap })
              .onClick(() => {
                this.searchKeyWord = '';
                this.searching = false;
              })
          }
        }
        .borderRadius(size.middleAvater)
        .backgroundColor(colors.pageBackground)
        .layoutWeight(1)

        Button('搜索', { type: ButtonType.Capsule, stateEffect: true })
          .backgroundColor(colors.primary)
          .width(size.btnWidth)
          .height(size.inputHeight)
          .onClick(this.useSearch)
      }.blockStyle()

      if (this.searching) {
        if (!this.loading) {
          if (this.searchMusicList.length === 0) {
            Column() {
              Text("暂无搜索结果")
                .width('100%')
                .height(size.bigAvater)
                .textAlign(TextAlign.Center)
            }.blockStyle()
          } else {
            Scroll() {
              Column({ space: size.middleGap }) {
                ForEach(this.searchMusicList, (item: MusicInterface, index: number) => {
                  Row({ space: size.middleGap }) {
                    Image(/http[s]?:\/\//.test(item.cover) ? item.cover.replace('{size}', '480') : HOST + item.cover)
                      .width(size.middleAvater)
                      .aspectRatio(1)
                      .borderRadius(size.middleAvater)
                    Column({ space: size.smallGap }) {
                      Text(item.songName)
                      Text(item.authorName).fontColor(colors.gray)
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)

                    Image(this.musicStorage?.musicItem?.id === item.id ? $r("app.media.icon_music_playing") :
                    $r("app.media.icon_music_play"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                      .onClick(() => {
                      })
                    Image(item.isLike ? $r("app.media.icon_like_active") : $r("app.media.icon_like"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                      .margin({ left: size.middleGap })
                      .onClick(() => this.useLike(item, index))
                    Image($r("app.media.icon_music_menu"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                  }
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => this.usePlay(item, index))

                  if (index !== this.searchMusicList.length - 1) {
                    Divider().height(1).color(colors.borderColor)
                  }
                })
              }.blockStyle().margin({ top: 0, bottom: size.middleGap }).justifyContent(FlexAlign.Start)
            }.layoutWeight(1).onScrollEdge(this.useLoadMore)
          }
        }
      } else {
        Column() {
          TitleComponent({ title: "历史搜索", showMarginBottom: false })
          Flex({ wrap: FlexWrap.Wrap, direction: FlexDirection.Row, justifyContent: FlexAlign.SpaceBetween }) {
            ForEach(this.searchRecordList, (item: string) => {
              Button(item)
                .fontColor(colors.gray)
                .margin({ top: size.middleGap })
                .height(size.inputHeight)
                .backgroundColor(colors.pageBackground)
                .borderRadius(size.middleBorderRaduis * 2)
                .onClick(() => this.useLabelSearch(item))
                .padding({ left: size.middleGap * 2, right: size.middleGap * 2 })
            })
          }
        }.blockStyle()
      }
    }
      .padding({ left: size.middleGap, right: size.middleGap })
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(colors.pageBackground)
  }
}