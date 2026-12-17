import * as colors from '../theme/color';
import * as size from '../theme/size';
import AvaterComponent from '../components/AvaterComponent';
import { HOST, USER_DATA } from '../common/constant';
import {
  getFavoriteAuthorService,
  getMusicPlayMenuService,
  getMusicRecordService,
  getFavoriteDirectoryService,
  deleteFavoriteDirectoryService,
  deleteFavoriteAuthorService,
  deleteMusicLikeService,
  getMusicListByFavoriteIdService,
  getMusicLikeService,
  getUserVipInfoService,
  getVipPackageListService,
  createVipOrderService,
  payVipOrderService
} from '../service/Index';
import { MusicAuthorInterface } from '../interface/Index';
import { FavoriteDirectoryInterface, MusicInterface, UserDataInterface, VipInfoInterface, VipPackageInterface, VipOrderInterface } from '../interface/Index';
import router from '@ohos.router';
import MusicAvaterComponent from './MusicAvaterComponent';
import BottomDialogComponent from './BottomDialogComponent';
import CreateFavoriteDirectory from './CreateFavoriteDirectory';
import promptAction from '@ohos.promptAction';
import display from '@ohos.display';
import DialogComponent from "./DialogComponent";
import { getMusicCover } from '../utils/common';

@Component
export default struct MusicMyComponent {
  scroller: Scroller = new Scroller()
  @StorageLink(USER_DATA) userData: UserDataInterface = {} as UserDataInterface;
  @State dimensions: number = size.middleAvater; // 导入的值不能直接传给组件
  @State myFavoriteDirectoryList: Array<FavoriteDirectoryInterface> = []; // 我的歌单
  @State myFavoriteAuthorList: Array<MusicAuthorInterface> = []; // 我关注的歌手列表
  @State myRecordMusicList: Array<MusicInterface> = []; // 我听过的歌曲
  @State myLikeMusicList: Array<MusicInterface> = []; // 我创作的歌曲
  @State myLikeMusicTotal: number = 0;
  @State isFoldFavoriteDirectory: boolean = false; // 是否折叠我的歌单
  @State isFoldRecordMusic: boolean = false; // 是否折叠我听过的歌曲
  @State isFoldFavoriteAuthor: boolean = false; // 是否折叠我关注的歌手
  @State isFoldMusicLike: boolean = false; // 是否折叠我喜欢的音乐
  @State myFavoriteAuthorTotal: number = 0; // 我关注的歌手总数
  @State myRecordMusicTotal: number = 0; // 我听过的歌曲总数
  @State isShowAddDirectory: boolean = false; // 是否显示添加收藏夹弹窗
  @State vipInfo: VipInfoInterface = {} as VipInfoInterface; // 当前用户会员信息
  @State vipDays: number = 0; // 会员剩余天数（未过期）/ 已过期天数（已过期）
  @State vipPackageList: Array<VipPackageInterface> = []; // 会员套餐列表
  @State selectVipPackageId: number = 0; // 选中的套餐id
  @State vipOrder: VipOrderInterface = {} as VipOrderInterface; // 待支付的会员订单
  private favoriteDialogController: CustomDialogController | null = null;
  private deleteDialogController: CustomDialogController | null = null;
  private vipPackageDialogController: CustomDialogController | null = null;
  private vipPayDialogController: CustomDialogController | null = null;

  @Styles
  blockStyle(){
    .backgroundColor(colors.white)
    .borderRadius(size.middleBorderRaduis)
    .padding(size.middleGap)
    .width('100%')
    .margin({ top: size.middleGap })
  }

  /**
   * @description: 跳转到歌单列表页
   * @date: 2024-07-16 22:37
   * @author wuwenqiang
   */
  useMusicFavoriteList(item: FavoriteDirectoryInterface) {
    router.pushUrl({
      url: 'pages/MusicFavoriteListPage', // 目标url
      params: {
        favoriteDirectory: item
      }
    });
  }

  /**
   * @description: 跳转到歌单列表页
   * @date: 2024-07-16 22:37
   * @author wuwenqiang
   */
  useAddDirectory() {
    this.favoriteDialogController = new CustomDialogController({
      customStyle: true,
      builder: BottomDialogComponent({
        dialogHeight: '80%',
        builder: this.favoriteBuilder.bind(this)
      }),
      alignment: DialogAlignment.Bottom,
    })
    this.favoriteDialogController.open()
  }

  /**
   * @author: wuwenqiang
   * @description: 收藏夹
   * @date: 2024-07-01 21:45
   */
  @Builder
  favoriteBuilder() {
    Column() {
      Row() {
        Blank()
          .width(size.smallIcon)
          .height(size.smallIcon)
          .margin({ right: size.middleGap })
        Text('创建收藏夹')
          .padding(size.middleGap)
          .textAlign(TextAlign.Center)
          .border({
            width: { bottom: 1 },
            color: { bottom: colors.borderColor },
            style: { bottom: BorderStyle.Solid }
          }).layoutWeight(1)
        Image($r("app.media.icon_close"))
          .width(size.smallIcon)
          .height(size.smallIcon)
          .opacity(0.5)
          .onClick(() => {
            this.favoriteDialogController?.close()
          })
          .margin({ right: size.middleGap })
      }.justifyContent(FlexAlign.Center)

      CreateFavoriteDirectory({
        onCreateDirectory: (favoriteDirectory: FavoriteDirectoryInterface) => {
          this.favoriteDialogController?.close();
          this.myFavoriteDirectoryList.unshift(favoriteDirectory);
        },
        onCancleCreateDirectory: () => {
          this.favoriteDialogController?.close()
        }
      })
    }
  }

  aboutToAppear() {
    getMusicLikeService(1, 5).then((res) => {
      this.myLikeMusicTotal = res.total;
      this.myLikeMusicList = res.data;
    })
    getFavoriteAuthorService(1, 5).then((res) => {
      this.myFavoriteAuthorTotal = res.total;
      this.myFavoriteAuthorList = res.data;
    });
    getFavoriteDirectoryService(0).then(res => {
      this.myFavoriteDirectoryList = res.data;
    });
    getMusicRecordService(1, 10).then(res => {
      this.myRecordMusicTotal = res.total;
      this.myRecordMusicList = res.data;
    });
    // 会员信息：expireTime 为 null 表示不是会员
    this.useGetVipInfo();
  }

  /**
   * @description: 获取当前用户会员信息（进入页面和支付成功后都会调用，刷新 VIP 标签与剩余天数）
   * @date: 2026-12-16 23:15
   * @author wuwenqiang
   */
  useGetVipInfo() {
    getUserVipInfoService().then(res => {
      this.vipInfo = res.data ?? ({} as VipInfoInterface);
      this.vipDays = this.useVipDays();
    }).catch((e: Error) => {
      console.error(`获取会员信息失败: ${JSON.stringify(e)}`);
    });
  }

  /**
   * @description: 打开会员套餐选择弹窗（先拉取上架套餐列表）
   * @date: 2026-12-16 23:16
   * @author wuwenqiang
   */
  useOpenVipPackageDialog() {
    getVipPackageListService().then(res => {
      this.vipPackageList = res.data ?? [];
      if (this.vipPackageList.length === 0) {
        promptAction.showToast({ message: '暂无可购买的套餐', duration: 2000 });
        return;
      }
      if (!this.vipPackageList.some(item => item.id === this.selectVipPackageId)) {
        this.selectVipPackageId = this.vipPackageList[0].id; // 默认选中第一个套餐
      }
      this.vipPackageDialogController = new CustomDialogController({
        customStyle: true,
        builder: BottomDialogComponent({
          dialogHeight: '60%',
          builder: this.vipPackageBuilder.bind(this)
        }),
        alignment: DialogAlignment.Bottom,
      });
      this.vipPackageDialogController.open();
    }).catch((e: Error) => {
      console.error(`获取会员套餐失败: ${JSON.stringify(e)}`);
      promptAction.showToast({ message: '获取套餐失败', duration: 2000 });
    });
  }

  /**
   * @description: 选择套餐
   * @date: 2026-12-16 23:17
   * @author wuwenqiang
   */
  useSelectVipPackage(packageId: number) {
    this.selectVipPackageId = packageId;
  }

  /**
   * @description: 点击购买：创建会员订单，成功后弹出确认支付弹窗
   * @date: 2026-12-16 23:18
   * @author wuwenqiang
   */
  useCreateVipOrder() {
    const vipPackage = this.vipPackageList.find(item => item.id === this.selectVipPackageId);
    if (vipPackage == null) {
      promptAction.showToast({ message: '请选择套餐', duration: 2000 });
      return;
    }
    createVipOrderService(vipPackage.id).then(res => {
      if (res.status === 'SUCCESS' && res.data?.orderNo) {
        this.vipOrder = res.data;
        this.vipPackageDialogController?.close();
        this.useOpenVipPayDialog();
      } else {
        promptAction.showToast({ message: res.msg ?? '创建订单失败', duration: 2000 });
      }
    }).catch((e: Error) => {
      console.error(`创建会员订单失败: ${JSON.stringify(e)}`);
      promptAction.showToast({ message: '创建订单失败', duration: 2000 });
    });
  }

  /**
   * @description: 打开确认支付弹窗（显示套餐名称和价格）
   * @date: 2026-12-16 23:19
   * @author wuwenqiang
   */
  useOpenVipPayDialog() {
    this.vipPayDialogController = new CustomDialogController({
      customStyle: true,
      builder: BottomDialogComponent({
        dialogHeight: '40%',
        builder: this.vipPayBuilder.bind(this)
      }),
      alignment: DialogAlignment.Bottom,
    });
    this.vipPayDialogController.open();
  }

  /**
   * @description: 确认支付（mock 支付），成功后重新获取会员信息刷新 VIP 标签与剩余天数
   * @date: 2026-12-16 23:20
   * @author wuwenqiang
   */
  usePayVipOrder() {
    const orderNo = this.vipOrder?.orderNo;
    if (!orderNo) {
      promptAction.showToast({ message: '订单不存在', duration: 2000 });
      return;
    }
    payVipOrderService(orderNo).then(res => {
      if (res.status === 'SUCCESS') {
        this.vipPayDialogController?.close();
        promptAction.showToast({ message: res.msg || '支付成功', duration: 2000 });
        this.useGetVipInfo(); // 支付成功后刷新会员标签和剩余天数
      } else {
        promptAction.showToast({ message: res.msg ?? '支付失败', duration: 2000 });
      }
    }).catch((e: Error) => {
      console.error(`支付会员订单失败: ${JSON.stringify(e)}`);
      promptAction.showToast({ message: '支付失败', duration: 2000 });
    });
  }

  /**
   * @description: 会员套餐选择弹窗内容（网格三列，套餐多时自动换行并滚动）
   * @date: 2026-12-16 23:21
   * @author wuwenqiang
   */
  @Builder
  vipPackageBuilder() {
    Column() {
      Row() {
        Blank().width(size.smallIcon).height(size.smallIcon).margin({ right: size.middleGap })
        Text('选择会员套餐')
          .padding(size.middleGap)
          .textAlign(TextAlign.Center)
          .border({
            width: { bottom: 1 },
            color: { bottom: colors.borderColor },
            style: { bottom: BorderStyle.Solid }
          }).layoutWeight(1)
        Image($r("app.media.icon_close"))
          .width(size.smallIcon)
          .height(size.smallIcon)
          .opacity(size.opacity)
          .margin({ right: size.middleGap })
          .onClick(() => {
            this.vipPackageDialogController?.close()
          })
      }.justifyContent(FlexAlign.Center)

      Grid() {
        ForEach(this.vipPackageList, (item: VipPackageInterface) => {
          GridItem() {
            Column() {
              Text(item.name).fontWeight(FontWeight.Bold)
              Text(`¥${item.price.toFixed(2)}`)
                .fontColor(colors.primary)
                .fontSize(size.bigFont)
                .fontWeight(FontWeight.Bold)
                .margin({ top: size.smallGap, bottom: size.smallGap })
              Text(item.description ?? '')
                .fontColor(colors.gray)
                .fontSize(size.middleFont - 5)
                .textAlign(TextAlign.Center)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .height(size.barHeight * 2) // 固定套餐卡片高度，避免撑满弹窗剩余空间
            .justifyContent(FlexAlign.Center)
            .padding(size.smallGap)
            .border({
              width: this.selectVipPackageId === item.id ? 2 : 1,
              color: colors.primary,
              radius: size.smallBorderRaduis
            })
            .backgroundColor(this.selectVipPackageId === item.id ? colors.pageBackground : colors.white)
            .onClick(() => {
              this.useSelectVipPackage(item.id);
            })
          }
        }, (item: VipPackageInterface) => item.id.toString())
      }
      .columnsTemplate('1fr 1fr 1fr')
      .columnsGap(size.smallGap)
      .rowsGap(size.smallGap)
      .padding({ left: size.middleGap, right: size.middleGap, top: size.middleGap })
      .layoutWeight(1)

      Button('购买', { type: ButtonType.Capsule, stateEffect: true })
        .backgroundColor(colors.primary)
        .width('80%')
        .height(size.btnHeight)
        .margin({ top: size.smallGap, bottom: size.middleGap })
        .onClick(() => {
          this.useCreateVipOrder()
        })
    }.width('100%').height('100%')
  }

  /**
   * @description: 确认支付弹窗内容（套餐名称 + 价格 + 确认支付按钮）
   * @date: 2026-12-16 23:22
   * @author wuwenqiang
   */
  @Builder
  vipPayBuilder() {
    Column() {
      Row() {
        Blank().width(size.smallIcon).height(size.smallIcon).margin({ right: size.middleGap })
        Text('确认支付')
          .padding(size.middleGap)
          .textAlign(TextAlign.Center)
          .border({
            width: { bottom: 1 },
            color: { bottom: colors.borderColor },
            style: { bottom: BorderStyle.Solid }
          }).layoutWeight(1)
        Image($r("app.media.icon_close"))
          .width(size.smallIcon)
          .height(size.smallIcon)
          .opacity(size.opacity)
          .margin({ right: size.middleGap })
          .onClick(() => {
            this.vipPayDialogController?.close()
          })
      }.justifyContent(FlexAlign.Center)

      Column() {
        Text(this.vipOrder?.packageName ?? '').fontWeight(FontWeight.Bold)
        Text(`¥${(this.vipOrder?.price ?? 0).toFixed(2)}`)
          .fontColor(colors.primary)
          .fontSize(size.bigFont)
          .fontWeight(FontWeight.Bold)
          .margin({ top: size.middleGap })
      }.layoutWeight(1).justifyContent(FlexAlign.Center)

      Button('确认支付', { type: ButtonType.Capsule, stateEffect: true })
        .backgroundColor(colors.primary)
        .width('80%')
        .height(size.btnHeight)
        .margin({ bottom: size.middleGap })
        .onClick(() => {
          this.usePayVipOrder()
        })
    }.width('100%').height('100%')
  }

  /**
   * @description: 会员是否有效（expireTime 存在且晚于当前时间）
   * @date: 2026-12-16 22:30
   * @author wuwenqiang
   */
  useIsVipActive(): boolean {
    const expireTime = this.vipInfo?.expireTime;
    if (!expireTime) return false;
    const expireDate = new Date(String(expireTime).replace(' ', 'T'));
    if (isNaN(expireDate.getTime())) return false;
    return expireDate.getTime() > Date.now();
  }

  /**
   * @description: 会员剩余天数（未过期）/ 已过期天数（已过期），不足一天按一天算
   * @date: 2026-12-16 22:31
   * @author wuwenqiang
   */
  useVipDays(): number {
    const expireTime = this.vipInfo?.expireTime;
    if (!expireTime) return 0;
    const expireDate = new Date(String(expireTime).replace(' ', 'T'));
    if (isNaN(expireDate.getTime())) return 0;
    const oneDayTime = 24 * 60 * 60 * 1000;
    return Math.ceil(Math.abs(expireDate.getTime() - Date.now()) / oneDayTime);
  }

  /**
   * @description: 会员天数标签文案：未过期显示剩余xx天，已过期显示已过期xx天
   * @date: 2026-12-16 22:32
   * @author wuwenqiang
   */
  useVipDayLabel(): string {
    if (this.vipInfo?.isForever === 1) return '永久会员';
    return this.useIsVipActive() ? `剩余${this.vipDays}天` : `已过期${this.vipDays}天`;
  }

  /**
   * @author: wuwenqiang
   * @description: 删除弹窗
   * @date: 2025-04-13 12:07
   */
  @Builder
  DeleteButton(id: number, index: number, type: string, title: string) {
    Column() {
      Text('删除')
        .fontColor(Color.White)
        .fontSize(16)
    }
    .justifyContent(FlexAlign.Center)
    .width(80)
    .height('100%')
    .backgroundColor(colors.warn)
    .onClick(() => {
      this.deleteDialogController = new CustomDialogController({
        customStyle: false,
        builder: DialogComponent({
          title: title,
          cancel: () => {
            this.deleteDialogController?.close();
          },
          confirm: () => {
            if (type === "收藏夹") {
              deleteFavoriteDirectoryService(id).then(() => {
                promptAction.showToast({
                  message: "删除收藏夹成功",
                  duration: 2000,
                  bottom: px2vp(display.getDefaultDisplaySync().height) / 2
                })
                this.myFavoriteDirectoryList.splice(index, 1);
                this.deleteDialogController?.close();
              })
            } else if (type === "歌手") {
              deleteFavoriteAuthorService(id).then((res) => {
                promptAction.showToast({
                  message: "删除歌手成功",
                  duration: 2000,
                  bottom: px2vp(display.getDefaultDisplaySync().height) / 2
                })
                this.myFavoriteAuthorList.splice(index, 1);
                this.deleteDialogController?.close();
              })
            } else {
              deleteMusicLikeService(id).then((res) => {
                promptAction.showToast({
                  message: "删除歌曲成功",
                  duration: 2000,
                  bottom: px2vp(display.getDefaultDisplaySync().height) / 2
                })
                this.myLikeMusicList.splice(index, 1);
                this.deleteDialogController?.close();
              })
            }

          },
        }),
        alignment: DialogAlignment.Center,
      })
      this.deleteDialogController.open()
    })
  }

  build() {
    Scroll(this.scroller) {
      Column() {
        Row() {
          AvaterComponent({ dimensions: this.dimensions })
          Column() {
            Row() {
              Text(this.userData?.username).fontWeight(FontWeight.Bold)
              // expireTime 为空表示不是当前用户会员，不显示 VIP 标签
              if (this.vipInfo?.expireTime) {
                Text('VIP')
                  .fontSize(size.middleFont - 5)
                  .fontColor(this.useIsVipActive() ? colors.primary : colors.gray)
                  .border({
                    width: 1,
                    color: this.useIsVipActive() ? colors.primary : colors.gray,
                    radius: size.smallBorderRaduis
                  })
                  .padding({ left: size.miniGap, right: size.miniGap })
                  .margin({ left: size.smallGap })
                Text(this.useVipDayLabel())
                  .fontSize(size.middleFont - 5)
                  .fontColor(this.useIsVipActive() ? colors.primary : colors.gray)
                  .border({
                    width: 1,
                    color: this.useIsVipActive() ? colors.primary : colors.gray,
                    radius: size.smallBorderRaduis
                  })
                  .padding({ left: size.miniGap, right: size.miniGap })
                  .margin({ left: size.miniGap })
              }
            }.alignItems(VerticalAlign.Center)
            Text(this.userData?.sign).fontColor(colors.gray)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: size.middleGap })

          Image($r('app.media.icon_shop'))
              .height(size.middleIcon)
              .width(size.middleIcon)
              .margin({ left: size.smallGap })
              .onClick(() => {
                this.useOpenVipPackageDialog(); // 点击购买图标：弹出套餐选择弹窗
              })

          Blank().width(size.middleGap)

          Image($r('app.media.icon_edit'))
            .height(size.middleIcon)
            .width(size.middleIcon)
            .onClick(() => router.pushUrl({ url: 'pages/UserPage' }))

            
        }.blockStyle().alignItems(VerticalAlign.Center)

        Column() {
          Row() {
            Image($r("app.media.icon_down"))
              .width(size.smallIcon)
              .height(size.smallIcon)
              .colorFilter(colors.borderColor)
              .onClick(() => {
                this.isFoldFavoriteDirectory = !this.isFoldFavoriteDirectory;
                getMusicPlayMenuService().then(res => {
                  this.myFavoriteDirectoryList = res.data;
                });
              })
              .rotate({ angle: this.isFoldFavoriteDirectory ? 90 : 0 })
            Text("我的歌单").margin({ left: size.middleGap })
            Blank()
            Image($r("app.media.icon_add"))
              .width(size.smallIcon)
              .height(size.smallIcon)
              .onClick(this.useAddDirectory.bind(this))
          }.width('100%')

          if (!this.isFoldFavoriteDirectory) {
            Blank().height(size.middleGap)
            List() {
              ForEach(this.myFavoriteDirectoryList, (item: FavoriteDirectoryInterface, index: number) => {
                ListItem() {
                  Row({ space: size.middleGap }) {
                    MusicAvaterComponent({
                      avater: item.cover?.toString(),
                      title: item.name[0],
                      dimension: Number(size.middleAvater),
                      type: 'music'
                    })
                    Column() {
                      Text(item.name)
                      Text((item?.total ?? 0).toString() + '首').fontColor(colors.gray)
                    }.alignItems(HorizontalAlign.Start)

                    Blank()
                    Image($r("app.media.icon_music_play"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                    Image($r("app.media.icon_music_menu"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                  }
                  .width('100%')
                  .padding({
                    top: index !== 0 ? size.middleGap : 0,
                    bottom: index !== this.myFavoriteDirectoryList.length - 1 ? size.middleGap : 0
                  })
                  .border({
                    width: {
                      bottom: 1
                    },
                    color: {
                      bottom: index !== this.myFavoriteDirectoryList.length - 1 ? colors.borderColor : colors.white
                    },
                    style: {
                      bottom: BorderStyle.Solid
                    }
                  })
                  .onClick(() => this.useMusicFavoriteList(item))
                }.swipeAction({
                  end: () => {
                    return this.DeleteButton(item.id, index, "收藏夹", `是否删除收藏夹${item.name}`)
                  }
                })
              })
            }
          }
        }.blockStyle()

        Column() {
          Row() {
            Image($r("app.media.icon_down"))
              .width(size.smallIcon)
              .height(size.smallIcon)
              .colorFilter(colors.borderColor)
              .onClick(() => {
                this.isFoldMusicLike = !this.isFoldMusicLike;
                if (!this.isFoldMusicLike) {
                  getMusicLikeService(1, 5).then((res) => {
                    this.myLikeMusicTotal = res.total;
                    this.myLikeMusicList = res.data;
                  });
                }
              })
              .rotate({ angle: this.isFoldMusicLike ? 90 : 0 })
            Text("我喜欢的歌曲").margin({ left: size.middleGap })
            if (this.myRecordMusicTotal > 5) {
              Blank()
              Text("更多").fontColor(colors.gray).decoration({
                type: TextDecorationType.Underline,
                color: colors.gray
              }).onClick(() => {

              })
            }
            Blank()
          }.width('100%')

          if (!this.isFoldMusicLike) {
            Blank().height(size.middleGap)
            List() {
              ForEach(this.myLikeMusicList, (item: MusicInterface, index: number) => {
                ListItem() {
                  Row() {
                    Image(getMusicCover(item.cover))
                      .width(size.middleAvater)
                      .height(size.middleAvater)
                      .borderRadius(size.middleAvater)
                    Column() {
                      Text(item.authorName)
                    }.margin({ left: size.middleGap }).alignItems(HorizontalAlign.Start)

                    Text(`${item.authorName} - ${item.songName}`)
                      .layoutWeight(1)
                      .textOverflow({
                        overflow: TextOverflow.Ellipsis
                      })
                      .maxLines(1)
                      .width(0)
                    Image($r("app.media.icon_music_play"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                      .margin({ left: size.middleGap })
                    Image($r("app.media.icon_music_menu"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                      .margin({ left: size.middleGap })
                  }
                  .width('100%')
                  .padding({
                    top: index !== 0 ? size.middleGap : 0,
                    bottom: index !== this.myLikeMusicList.length - 1 ? size.middleGap : 0
                  })
                  .border({
                    width: {
                      bottom: 1
                    },
                    color: {
                      bottom: index !== this.myLikeMusicList.length - 1 ? colors.borderColor : colors.white
                    },
                    style: {
                      bottom: BorderStyle.Solid
                    }
                  })
                }.swipeAction({
                  end: () => {
                    return this.DeleteButton(item.id, index, "歌曲", `是否删除歌曲${item.songName}`)
                  }
                })
              })
            }

          }
        }.blockStyle()

        Column() {
          Row() {
            Image($r("app.media.icon_down"))
              .width(size.smallIcon)
              .height(size.smallIcon)
              .colorFilter(colors.borderColor)
              .onClick(() => {
                this.isFoldFavoriteAuthor = !this.isFoldFavoriteAuthor;
                if (!this.isFoldFavoriteAuthor) {
                  getFavoriteAuthorService(1, 5).then((res) => {
                    this.myFavoriteAuthorTotal = res.total;
                    this.myFavoriteAuthorList = res.data;
                  });
                }
              })
              .rotate({ angle: this.isFoldFavoriteAuthor ? 90 : 0 })
            Text("我关注的歌手").margin({ left: size.middleGap })
            if (this.myFavoriteAuthorTotal > 5) {
              Blank()
              Text("更多").fontColor(colors.gray).decoration({
                type: TextDecorationType.Underline,
                color: colors.gray
              }).onClick(() => {

              })
            }
            Blank()
          }.width('100%')

          if (!this.isFoldFavoriteAuthor) {
            Blank().height(size.middleGap)
            List() {
              ForEach(this.myFavoriteAuthorList, (item: MusicAuthorInterface, index: number) => {
                ListItem() {
                  Row() {
                    Image(item.avatar ?
                      (/http[s]?:\/\//.test(item.avatar) ? item.avatar.replace('{size}', '480') : HOST + item.avatar) :
                    $r("app.media.default_avater"))
                      .width(size.middleAvater)
                      .height(size.middleAvater)
                      .borderRadius(size.middleAvater)
                    Column() {
                      Text(item.authorName)
                      // getFavoriteAuthor 不返回 total（只有 getMusicAuthorList 返回），没有该字段时不显示歌曲数
                      if (item.total) {
                        Text(item.total.toString() + '首').fontColor(colors.gray)
                      }
                    }.margin({ left: size.middleGap }).alignItems(HorizontalAlign.Start)

                    Blank()
                    Image($r("app.media.icon_music_play"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                      .margin({ left: size.middleGap })
                    Image($r("app.media.icon_music_menu"))
                      .width(size.smallIcon)
                      .height(size.smallIcon)
                      .margin({ left: size.middleGap })
                  }
                  .width('100%')
                  .padding({
                    top: index !== 0 ? size.middleGap : 0,
                    bottom: index !== this.myFavoriteAuthorList.length - 1 ? size.middleGap : 0
                  })
                  .border({
                    width: {
                      bottom: 1
                    },
                    color: {
                      bottom: index !== this.myFavoriteAuthorList.length - 1 ? colors.borderColor : colors.white
                    },
                    style: {
                      bottom: BorderStyle.Solid
                    }
                  })
                }.swipeAction({
                  end: () => {
                    return this.DeleteButton(item.id, index, "歌手", `是否删除歌手${item.authorName}`)
                  }
                })
              })
            }

          }
        }.blockStyle()

        Column() {
          Row() {
            Image($r("app.media.icon_down"))
              .width(size.smallIcon)
              .height(size.smallIcon)
              .colorFilter(colors.borderColor)
              .onClick(() => {
                this.isFoldRecordMusic = !this.isFoldRecordMusic;
                if (!this.isFoldRecordMusic) {
                  getMusicRecordService(1, 10).then(res => {
                    this.myRecordMusicTotal = res.total;
                    this.myRecordMusicList = res.data;
                  });
                }
              })
              .rotate({ angle: this.isFoldRecordMusic ? 90 : 0 })
            Text("我听过的歌曲").margin({ left: size.middleGap })
            if (this.myRecordMusicTotal > 10) {
              Blank()
              Text("更多").fontColor(colors.gray).decoration({
                type: TextDecorationType.Underline,
                color: colors.gray
              }).onClick(() => {
                router.pushUrl({ url: 'pages/RecordMusicPage' })
              })
            }
          }.width('100%')

          if (!this.isFoldRecordMusic) { // 如果是展开状态
            Blank().height(size.middleGap)
            ForEach(this.myRecordMusicList, (item: MusicInterface, index: number) => {
              Row() {
                Image(item.cover ?
                  (/http[s]?:\/\//.test(item.cover) ? item.cover.replace('{size}', '480') : HOST + item.cover) :
                $r("app.media.default_avater"))
                  .width(size.middleAvater)
                  .height(size.middleAvater)
                  .borderRadius(size.middleAvater)
                Column() {
                  Text(item.songName)
                  Text(`听过${(item?.times ?? 0).toString()}次`).fontColor(colors.gray)
                }.margin({ left: size.middleGap }).alignItems(HorizontalAlign.Start)

                Blank()
                Image($r("app.media.icon_music_play"))
                  .width(size.smallIcon)
                  .height(size.smallIcon)
                  .margin({ left: size.middleGap })
                Image($r("app.media.icon_music_menu"))
                  .width(size.smallIcon)
                  .height(size.smallIcon)
                  .margin({ left: size.middleGap })
              }.width('100%')

              if (index !== this.myRecordMusicList.length - 1) {
                Blank().height(size.middleGap)
                Divider().height(1).color(colors.borderColor)
                Blank().height(size.middleGap)
              }
            })
          }
        }.blockStyle()

        Blank().height(size.middleGap)
      }
    }
    .scrollable(ScrollDirection.Vertical)
    .width("100%")
    .height("100%")
    .align(Alignment.Top)
    .backgroundColor(colors.pageBackground)
    .padding({ left: size.middleGap, right: size.middleGap, })
  }
}