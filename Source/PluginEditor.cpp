/*
 * Copyright (c) 2026 Sergiy Trushel <st@sttek.com>
 */

#include "PluginEditor.h"
#include "BinaryData.h"

//==============================================================================
EmptyVoidAudioProcessorEditor::EmptyVoidAudioProcessorEditor (EmptyVoidAudioProcessor& p)
    : AudioProcessorEditor (p), audioProcessor (p)
{
    setSize (512, 256);
}

EmptyVoidAudioProcessorEditor::~EmptyVoidAudioProcessorEditor()
{
}

//==============================================================================
void EmptyVoidAudioProcessorEditor::paint (juce::Graphics& g)
{
    // Try to load and draw background image from embedded binary data
    int dataSize = 0;
    const char* data = nullptr;

    // Try different possible resource name formats
    juce::String resourceNames[] = {
        "background",
        "background_png",
        "background.png"
    };

    for (const auto& name : resourceNames)
    {
        data = EmptyVoidResources::getNamedResource(name.toRawUTF8(), dataSize);
        if (data != nullptr && dataSize > 0)
            break;
    }

    if (data != nullptr && dataSize > 0)
    {
        juce::MemoryInputStream stream(data, dataSize, false);
        juce::PNGImageFormat pngFormat;
        auto image = pngFormat.decodeImage(stream);

        if (image.isValid())
        {
            g.drawImage(image, getLocalBounds().toFloat(), juce::RectanglePlacement::fillDestination);
        }
        else
        {
            g.fillAll (getLookAndFeel().findColour (juce::ResizableWindow::backgroundColourId));
        }
    }
    else
    {
        g.fillAll (getLookAndFeel().findColour (juce::ResizableWindow::backgroundColourId));
    }
}

void EmptyVoidAudioProcessorEditor::resized()
{
}
