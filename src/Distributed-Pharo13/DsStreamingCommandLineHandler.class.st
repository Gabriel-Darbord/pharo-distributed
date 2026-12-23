"
I start DsStreamingCommand in Pharo 13:

	pharo --headless my.image hadoop-streaming map DsWordCount
"
Class {
	#name : 'DsStreamingCommandLineHandler',
	#superclass : 'DsCommandLineHandler',
	#category : 'Distributed-Pharo13',
	#package : 'Distributed-Pharo13'
}

{ #category : 'accessing' }
DsStreamingCommandLineHandler class >> commandName [

	^ 'hadoop-streaming'
]

{ #category : 'accessing' }
DsStreamingCommandLineHandler class >> description [

	^ 'Map or reduce for Hadoop Streaming'
]
