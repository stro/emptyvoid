/*
 * Copyright (c) 2026 Sergiy Trushel <st@sttek.com>
 */

#include "PluginEditor.h"
#include "BinaryData.h"

//==============================================================================
EmptyVoidAudioProcessorEditor::EmptyVoidAudioProcessorEditor (EmptyVoidAudioProcessor& p)
    : AudioProcessorEditor (p),
      background (juce::ImageCache::getFromMemory (EmptyVoidResources::background_png,
                                                   EmptyVoidResources::background_pngSize))
{
    setSize (512, 256);
}

EmptyVoidAudioProcessorEditor::~EmptyVoidAudioProcessorEditor()
{
}

//==============================================================================
void EmptyVoidAudioProcessorEditor::paint (juce::Graphics& g)
{
    if (background.isValid())
        g.drawImage (background, getLocalBounds().toFloat(), juce::RectanglePlacement::fillDestination);
    else
        g.fillAll (getLookAndFeel().findColour (juce::ResizableWindow::backgroundColourId));
}

void EmptyVoidAudioProcessorEditor::resized()
{
}
