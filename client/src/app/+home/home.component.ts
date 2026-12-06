import { Component, ElementRef, inject, OnDestroy, OnInit, viewChild, ChangeDetectionStrategy } from '@angular/core'
import { DisableForReuseHook, PeerTubeRouterService, ServerService, UserService } from '@app/core'
import { CustomPageService } from '@app/shared/shared-main/custom-page/custom-page.service'
import { Video } from '@app/shared/shared-main/video/video.model'
import { AdvancedSearch } from '@app/shared/shared-search/advanced-search.model'
import { SearchService } from '@app/shared/shared-search/search.service'
import { MiniatureDisplayOptions, VideoMiniatureComponent } from '@app/shared/shared-video-miniature/video-miniature.component'
import { User } from '@app/core/users/user.model'
import { catchError, debounceTime, forkJoin, fromEvent, of, Subscription } from 'rxjs'
import { CustomMarkupContainerComponent } from '../shared/shared-custom-markup/custom-markup-container.component'

@Component({
  templateUrl: './home.component.html',
  styleUrls: [ './home.component.scss' ],
  changeDetection: ChangeDetectionStrategy.Eager,
  imports: [ CustomMarkupContainerComponent, VideoMiniatureComponent ]
})
export class HomeComponent implements OnInit, OnDestroy, DisableForReuseHook {
  private customPageService = inject(CustomPageService)
  private searchService = inject(SearchService)
  private userService = inject(UserService)
  private sub: Subscription
  private peertubeRouter = inject(PeerTubeRouterService)
  private server = inject(ServerService)
  private disabled = false

  readonly contentWrapper = viewChild<ElementRef<HTMLInputElement>>('contentWrapper')

  homepageContent: string
  instanceName = this.server.getHTMLConfig().instance.name

  user: User
  latestVideos: Video[] = []
  popularVideos: Video[] = []
  loadingVideos = true

  videoDisplayOptions: MiniatureDisplayOptions = {
    date: true,
    views: true,
    by: true,
    avatar: false,
    privacyLabel: false
  }

  ngOnInit () {
    this.customPageService.getInstanceHomepage()
      .subscribe(({ content }) => this.homepageContent = content)

    forkJoin({
      user: this.userService.getAnonymousOrLoggedUser(),
      latest: this.loadVideoShelf('-publishedAt'),
      popular: this.loadVideoShelf('-views')
    }).subscribe(({ user, latest, popular }) => {
      this.user = user
      this.latestVideos = latest.data
      this.popularVideos = popular.data
      this.loadingVideos = false
    })

    // If this has been a redirection from the homepage,
    // replace the URL on scroll to correctly restore scroll position on web browser back button
    if (window.location.pathname === '/') {
      this.sub = fromEvent(window, 'scroll')
        .pipe(debounceTime(250))
        .subscribe(() => {
          if (this.disabled) return

          if (window.pageYOffset > 300) {
            this.peertubeRouter.silentNavigate([], {})
            this.sub.unsubscribe()
            this.sub = undefined
          }
        })
    }
  }

  ngOnDestroy () {
    if (this.sub) this.sub.unsubscribe()
  }

  disableForReuse () {
    this.disabled = true
  }

  enabledForReuse () {
    this.disabled = true
  }

  private loadVideoShelf (sort: string) {
    return this.searchService.searchVideos({
      componentPagination: { currentPage: 1, itemsPerPage: 12 },
      advancedSearch: new AdvancedSearch({
        resultType: 'videos',
        searchTarget: 'local',
        sort
      })
    }).pipe(
      catchError(() => of({ total: 0, data: [] as Video[] }))
    )
  }
}
