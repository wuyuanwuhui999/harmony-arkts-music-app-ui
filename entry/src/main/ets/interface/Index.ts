// 歌曲字段
import { PositionEnum, SocialEnum } from '../common/enum';
import media from '@ohos.multimedia.media';

export interface MyAwesomeData<T> {
  data: T;
  token: string;
  status:string;
  msg:string;
  total:number
}

export interface DeviceInterface{
  musicId:number|null
  categoryId?:number // 播放时所在分类id（仅分类列表的歌曲有，不传则不写分类统计）
  version:string,
  platform:string,
  device:string
}

export interface UserDataInterface {
  id: string;
  userAccount: string;
  createDate?: string;
  updateDate?: string;
  username:   string;
  telephone:  string;
  email:      string;
  avater:     string;
  birthday:   string;
  sex:        string;
  role:       string;
  password:   string;
  sign:       string;
  region:     string;
  disabled?:   number;
  permission?: number;
}

export interface MusicInterface  {
  id : number, //主键
  albumId : number, // 专辑id
  songName : string, // 歌曲名称
  authorName : string, // 歌手名称
  authorId : number, // 歌手id
  albumName : string, // 专辑
  version : string, // 版本
  language : string, // 语言
  publishDate : string, // 发布时间
  wideAudioId : number, // 未使用字段
  isPublish : number, // 是否发布
  bigPackId : number, // 未使用字段
  finalId : number, // 未使用字段
  audioId : number, // 音频id
  similarAudioId : string, // 未使用字段
  isHot : number, // 是否热门
  albumAudioId : number, // 音频专辑id
  audioGroupId : number, // 歌曲组id
  cover : string, // 歌曲图片
  playUrl : string, // 网络播放地址
  localPlayUrl : string, // 本地播放地址（列表接口不返回，播放地址统一走 getMusicDetail）
  localPreviewUrl? : string, // 本地试听地址（会员歌曲非会员播放试听地址）
  categoryId? : number, // 分类id（getMusicListByCategoryId 返回，播放时回传给 insertMusicRecord）
  duration? : number, // 歌曲总时长（秒），getMusicDetail 等接口返回
  needVip? : number, // 是否需要会员：1=会员专享 0=免费
  isPreview? : boolean, // 当前下发的是否为试听地址
  isVip? : boolean, // 当前用户是否为有效会员（仅 getMusicDetail 返回）
  isPurchased? : boolean, // 是否已购买该单曲（仅 getMusicDetail 返回，永久有效）
  price? : number, // 单曲价格（元，仅 getMusicDetail 返回，0=不单卖）
  sourceName : string, // 歌曲来源
  sourceUrl : string, // 来源地址
  createTime : string, // 创建时间
  updateTime : string, // 更新时间
  label : string, // 标签
  lyrics : string, // 歌词
  isLike : number, // 是否喜欢
  times? : number //  听过的次数，在获取播放记录的时候才有
}

// 歌曲分类字段
export interface MusicCategoryInterface {
  id : number,// 分类id
  img?: string,// 分类图片
  category : string, // 小分类名称
  classify?: string, // 大分类名称
  createTime? : string,// 创建时间
  updateTime? : string// 更新时间
}

// 歌手字段
export interface MusicAuthorInterface {
  id : number,//主键
  authorId : number,// 歌手id
  authorName: string,// 歌手名称
  language: string,// 语言
  isPublish : number,// 是否发布
  avatar: string,// 头像
  type : number,// 类型
  country: string,// 国家
  birthday: string,// 生日
  identity : number,// 身份
  rank : number,// 排名
  createTime: string,// 创建时间
  updateTime: string,// 更新时间
  total?: string// 歌曲总数（getMusicAuthorList 返回，getFavoriteAuthor 等接口不返回）
  isLike:number
}

// 点赞字段
export interface LikeInterface {
  id?:number,
  type:SocialEnum,
  relationId:number,// 朋友圈id
  userId?:string,// 用户id
  username?:string,// 用户名称
  createTime?:string,// 创建时间
  updateTime?:string// 更新时间
}

// 评论字段
export interface  CommentInterface {
  id:number,//主键
  content:string,//评论内容
  parentId:number,//父节点id
  type:string,// 类型
  topId:number,//顶级节点id
  relationId:number,//影片id
  createTime:string,//创建时间
  updateTime:string,//更新时间
  replyCount:number,//回复数量
  userId:string,//用户id
  username:string,//用户名
  avater:string,//用户头像
  replyUserId:string,//被回复者id
  replyUserName:string,//被回复者名称
  showCommentCount:string,//显示的回复数量
  replyPageNum:number,// 回复数量
  replyList:Array<CommentInterface>// 回复列表
}

export interface CircleInterface {
  id?:number,
  relationId:number,// 关联音乐audio_id或者电影movie_id
  content:string,// 朋友圈内容
  imgs?:string,// 朋友圈图片
  type:SocialEnum,// 类型
  permission:number,// 权限
  userId?:string,// 用户id
  username?:string,// 用户的昵称
  useravater?:string,// 用户头像
  createTime?:string,// 创建时间
  updateTime?:string,// 更新时间
  musicSongName?:string,// 歌曲名称
  musicAudioId?:string,// 歌曲id
  musicAuthorName?:string,// 歌曲作者
  musicAlbumName?:string,// 专辑名称
  musicCover?:string,// 音乐图片
  musicPlayUrl?:string,// 音乐播放地址
  musicLocalPlayUrl?:string,// 音乐本地播放地址
  musicLyrics?:string,// 歌词
  movieId?:string,// 电影id
  movieName?:string,// 电影名称
  movieDirector?:string,// 电影导演
  movieStar?:string,// 电影主演
  movieType?:string,// 电影类型
  movieCountryLanguage?:string,// 电影上映国家
  movieViewingState?:string,// 电影状态
  movieReleaseTime?:string,// 上映时间
  movieImg?:string,// 电影海报
  movieClassify?:string,// 电影分类
  movieLocalImg?:string,// 电影本地图片
  movieScore?:string,// 电影得分
  circleLikes?:Array<LikeInterface>,
  circleComments?: Array<CommentInterface>
}

export interface MuiscPlayMenuInterface {
  id:number,//主键
  name:string,// 歌单名称
  userId:string;// 用户id
  total:number;// 歌单里面的歌曲总数
  cover:string;// 歌单封面
  createTime:string;// 创建时间
  updateTime:string;// 更新时间
}

export enum LoopMode {
  ORDER = "ORDER",// 顺序播放
  RANDOM = "RANDOM",// 随机播放
  REPEAT = "REPEAT",// 单曲循环
}

// 音乐仓库
export interface MusicStorageInterface {
  musicItem: MusicInterface | null,
  audio?: media.AVPlayer,
  isPlaying: boolean,
  isInitPlayer:boolean,// 是否已经初始化播放器
  musicList: Array<MusicInterface>,
  classifyName: string,// 播放分类的名称
  playIndex: number,// 播放的下标
  total: number,
  loop: LoopMode// 默认顺序播放
  playList: Array<MusicInterface>,// 还没有播放的音乐
  recordList: Array<MusicInterface>// 已经播放的歌曲
  recordId?: number, // 当前播放记录id（insertMusicRecord 返回的 data.id，上报播放时长用）
  playDuration?: number // 当前播放时长（秒，timeUpdate 时更新）
}

// 播放记录字段（insertMusicRecord 返回）
export interface MusicRecordInterface {
  id : number, // 播放记录id（updateMusicRecordPlayDuration 的 recordId）
  musicId : number, // 音乐id
  categoryId? : number, // 分类id（分类列表播放时才有）
  playDuration? : number, // 已上报的播放时长（秒）
  userId? : string, // 用户id
  platform? : string, // 平台
  version? : string, // 版本
  device? : string, // 设备
  createTime? : string, // 创建时间
  updateTime? : string // 更新时间
}

// 上报播放时长返回
export interface MusicRecordDurationInterface {
  recordId : number, // 播放记录id
  playDuration : number, // 本次上报的播放时长（秒）
  addedDuration : number // 本次累加的时长（秒）
}

// 上报播放时长入参
export interface MusicRecordDurationParamsInterface {
  recordId : number, // 播放记录id
  playDuration : number // 本次播放时长（秒）
}

export const enum SwitchEnum { // 切换模式
  NEXT,
  PREV
}

export interface  MuiscPlayMenuInterface {
  id:number,//主键
  name:string,// 歌单名称
  userId:string;// 用户id
  total:number;// 歌单里面的歌曲总数
  cover:string;// 歌单封面
  createTime:string;// 创建时间
  updateTime:string;// 更新时间
}

// 音乐收藏夹类型
export interface FavoriteDirectoryInterface {
  id?:number,//主键
  userId?:string;// 用户id
  name:string,// 用户名称
  checked?:number,// 当前这首歌曲是否在这个收藏夹内
  total?:number;// 歌单里面的歌曲总数
  createTime?:string;// 创建时间
  updateTime?:string;// 更新时间
  cover?:string;// 封面
}

// 音乐收藏夹音乐类型,只在提交时用到
export interface FavoriteMusicInterface {
  id?:number,//主键
  favoriteId:number;// 用户id
  musicId?:number,// 用户名称
  createTime?:string;// 创建时间
  updateTime?:string;// 更新时间
}

// 音乐分类
export interface MusicAuthorCategoryInterface{
  id:number,// 分类id
  categoryName:string,// 歌手分类名称
  rank:number,// 排名
  disabled:number,// 是否禁用
  createTime:string;// 创建时间
  updateTime:string;// 更新时间
}

// 添加以下接口
export interface LoginParamsInterface {
  userAccount: string;
  password: string;
}

export interface EmailParamsInterface {
  email: string;
}

export interface EmailCodeParamsInterface {
  email: string;
  code: string;
}

export interface ResetPasswordParamsInterface {
  email: string;
  password: string;
  code: string;
}

export interface UpdatePasswordParamsInterface {
  oldPassword: string;
  newPassword: string;
}

export interface VerifyUserParamsInterface {
  userAccount?: string;
  email?: string;
}

export interface MusicClassifyParamsInterface {
  musicClassify:MusicCategoryInterface
}

export interface FavoriteDirectoryParamsInterface{
  favoriteDirectory:FavoriteDirectoryInterface
}

export interface MusicAuthorParamsInterface{
  musicAuthor:MusicAuthorInterface
}

export interface MusicItemParamsInterface{
  musicItem:MusicInterface
}

export interface ChatModelInterface{
  id:string,
  modelName:string,
  updateTime:string,
  createTime:string
}
// 聊天气泡
export interface ChatInterface {
  type?:string,
  text?:string,
  position:PositionEnum,
  thinkContent?:string,
  responseContent?:string,
  musicList?:Array<MusicInterface> // <music> 标签解析出来的音乐列表（音乐卡片用）
}

// 聊天气泡
export interface ChatHistoryInterface {
  id: number;          // 主键
  userId: string;      // 用户id
  files?: string;       // 文件（
  chatId: string;      // 会话id
  prompt: string;      // 提示词
  content: string;     // 内容
  createTime: string;  // 创建时间
  thinkContent?:string,// 思考内容
  responseContent?:string,// 正文内容
  timeAgo:string;// xx分钟、小时、天、月前
}

export interface GroupedByChatIdInterface {
  [chatId: string]: ChatHistoryInterface[];
}

export interface GroupedByTimeAgoInterface {
  [timeAgo: string]:  ChatHistoryInterface[][];
}

// 会话列表字段（getChatSessionList）
export interface ChatSessionInterface {
  chatId: string, // 会话 id（点击后用它对 getChatHistoryDetail 拉该会话的多轮对话）
  title: string, // 会话标题（首条提问，超过 20 个字截断加 …）
  lastPrompt: string, // 最后一轮提问
  lastTime: string, // 最后对话时间
  turnCount?: number, // 会话轮次数（页面不再展示）
  timeAgo?: string // 最后对话时间的相对时间（刚刚/xx分钟前/...）
}

export interface ChatParamsInterface {
  prompt:string, // 提示词
  chatId:string, // 会话id
  modelId:string, // 模型id（getModelList 返回的 id）
  showThink?:boolean, // 是否显示思考过程
  tenant_id?:string // 租户id（可选）
}

// 会员信息字段（getUserVipInfo）
export interface VipInfoInterface {
  isVip : boolean, // 是否为有效会员（isForever=1 或 expireTime 晚于当前时间）
  isExpired : boolean, // 是否有会员记录但已过期
  isForever : number, // 是否永久会员：1=是 0=否
  vipLevel : number, // 会员等级
  startTime? : string, // 本段会员起始时间
  expireTime? : string, // 会员到期时间，为 null 表示不是会员
  packageId? : number, // 最近一次购买的套餐id
  packageName? : string, // 最近一次购买的套餐名称
  lastOrderNo? : string // 最近一次订单号
}

// 会员套餐字段（getVipPackageList）
export interface VipPackageInterface {
  id : number, // 套餐id
  name : string, // 套餐名称
  packageType : string, // duration=时长套餐 forever=永久
  price : number, // 现价（元）
  originalPrice? : number, // 原价（划线价）
  durationDays : number, // 有效天数（永久套餐为0）
  description? : string, // 套餐说明
  benefit? : Array<string>, // 权益说明
  isRecommend : number, // 是否推荐：1=推荐
  sort : number, // 排序，越小越靠前
  status : number // 1=上架 0=下架
}

// 会员订单字段（createVipOrder / payVipOrder）
export interface VipOrderInterface {
  orderNo : string, // 订单号
  payStatus : number, // 0=待支付 1=已支付 2=已取消
  payType? : string, // 支付方式（mock）
  payTime? : string, // 支付时间
  price : number, // 订单金额
  packageId : number, // 套餐id
  packageName : string, // 套餐名称
  durationDays : number, // 有效天数
  vipStartTime? : string, // 本单生效起点
  vipExpireTime? : string // 本单生效后的到期时间
}

// 单曲订单字段（getPendingMusicOrder / createMusicOrder / payMusicOrder）
export interface MusicOrderInterface {
  hasPendingOrder? : boolean, // 是否有待支付订单（getPendingMusicOrder 返回）
  orderNo? : string, // 订单号
  payStatus? : number, // 0=待支付 1=已支付 2=已取消
  payType? : string, // 支付方式（mock）
  payTime? : string, // 支付时间
  price? : number, // 订单金额（元）
  musicId : number, // 歌曲id
  songName? : string, // 歌曲名（订单快照）
  authorName? : string, // 歌手名（订单快照）
  cover? : string, // 封面（订单快照）
  createTime? : string, // 下单时间
  isPurchased? : boolean // 是否已拥有该单曲
}