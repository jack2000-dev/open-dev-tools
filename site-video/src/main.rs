use fframes::{RenderOptions, StaticMediaProvider, cli};
use fframes::cli::clap;
use odt_site_video::{DemoMedia, OdtDemoVideo};
use std::process::ExitCode;

#[derive(Debug, clap::Args)]
struct VideoArgs {}

fn main() -> ExitCode {
    let args = cli::parse::<VideoArgs>();
    let media = DemoMedia::prepare().expect("media");
    let video = OdtDemoVideo { media: &media };

    cli::new(
        &video,
        RenderOptions {
            media: Some(&media),
            load_system_fonts: true,
            ..Default::default()
        },
    )
    .args(args)
    .run()
}
