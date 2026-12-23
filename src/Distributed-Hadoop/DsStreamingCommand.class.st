"
I am the command that Hadoop Streaming starts as a mapper, a combiner or a reducer:

	pharo --headless my.image hadoop-streaming map DsWordCount
	pharo --headless my.image hadoop-streaming reduce DsWordCount

I read the standard input and write to the standard output. An error goes to the standard error, which Hadoop keeps in the log of the task, and ends the image with 1: Hadoop then tries the task again.
"
Class {
	#name : 'DsStreamingCommand',
	#superclass : 'ClapPharoApplication',
	#category : 'Distributed-Hadoop-Streaming',
	#package : 'Distributed-Hadoop',
	#tag : 'Streaming'
}

{ #category : 'command line' }
DsStreamingCommand class >> commandSpecification [

	<commandline>
	^ (ClapCommandSpec id: #'hadoop-streaming')
		  description: 'Be a mapper or a reducer of Hadoop Streaming';
		  commandClass: self;
		  addHelp;
		  addPositional: #step description: 'map or reduce';
		  addPositional: #job description: 'the name of a subclass of DsStreamingJob';
		  yourself
]

{ #category : 'execution' }
DsStreamingCommand >> execute [
	"Pharo 13 knows exitFailure: only of the context."

	[ self work ]
		on: Error
		do: [ :error |
				Stdio stderr
					nextPutAll: error signalerContext shortStack utf8Encoded;
					nextPut: 10.
				^ self context exitFailure: error description ].
	self exitSuccess
]

{ #category : 'private' }
DsStreamingCommand >> job [

	| name |
	name := (self positional: #job) value asString.
	^ (DsStreamingJob allSubclasses
		   detect: [ :each | each name = name ]
		   ifNone: [ DsError signal: 'This image has no subclass of DsStreamingJob with the name ' , name ]) new
]

{ #category : 'private' }
DsStreamingCommand >> work [

	| output step |
	output := ZnBufferedWriteStream on: Stdio stdout.
	step := (self positional: #step) value asString.
	step = 'map' ifTrue: [ self job mapFrom: Stdio stdin to: output ].
	step = 'reduce' ifTrue: [ self job reduceFrom: Stdio stdin to: output ].
	(#( 'map' 'reduce' ) includes: step) ifFalse: [ DsError signal: 'The step is map or reduce, not ' , step ].
	output flush
]
