"
I am Linux, or another Unix. I call the C library, and start a process with a shell.

	DsSystem current makePrivate: aDirectory
"
Class {
	#name : 'DsUnixSystem',
	#superclass : 'DsSystem',
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'libraries' }
DsUnixSystem >> canLoad: aString [

	^ DsDynamicLinker uniqueInstance canLoad: aString
]

{ #category : 'processes' }
DsUnixSystem >> commandOf: pid [

	| command |
	command := (LibC resultOfCommand: 'ps -ww -o command= -p ' , pid printString) trimBoth.
	^ command ifEmpty: [ nil ] ifNotEmpty: [ command ]
]

{ #category : 'processes' }
DsUnixSystem >> isRunning: pid [

	^ DsLibC uniqueInstance isRunning: pid
]

{ #category : 'processes' }
DsUnixSystem >> kill: pid [

	DsLibC uniqueInstance kill: pid
]

{ #category : 'libraries' }
DsUnixSystem >> libraryFilesOf: aName version: aString [
	"The system looks for a name without a directory in its own ones."

	| name |
	name := '{1}.so.{2}' format: {
			        aName.
			        aString }.
	^ {
		  name.
		  (Smalltalk vm binary parent / name) fullName.
		  (Smalltalk vm binary parent / 'lib' / name) fullName }
]

{ #category : 'files' }
DsUnixSystem >> makePrivate: aFileReference [

	DsLibC uniqueInstance makePrivate: aFileReference
]

{ #category : 'processes' }
DsUnixSystem >> processId [

	^ DsLibC uniqueInstance processId
]

{ #category : 'private' }
DsUnixSystem >> quoted: aString [
	"Answer the string as one word of the shell."

	^ String streamContents: [ :stream |
			  stream nextPut: $'.
			  aString do: [ :each |
					  each = $'
						  ifTrue: [ stream nextPutAll: '''\''''' ]
						  ifFalse: [ stream nextPut: each ] ].
			  stream nextPut: $' ]
]

{ #category : 'random' }
DsUnixSystem >> randomBytes: count [

	^ '/dev/urandom' asFileReference binaryReadStreamDo: [ :stream | stream next: count ]
]

{ #category : 'processes' }
DsUnixSystem >> start: words image: anImageFile log: aLogFile group: aGroup [

	| output |
	DsLibC uniqueInstance keepOpenFilesFromChildren.
	output := LibC resultOfCommand: (String streamContents: [ :stream |
				           stream nextPutAll: 'nohup'.
				           words do: [ :word |
						           stream
							           space;
							           nextPutAll: (self quoted: word) ].
				           stream
					           nextPutAll: ' > ';
					           nextPutAll: (self quoted: aLogFile fullName);
					           nextPutAll: ' 2>&1 < /dev/null & echo $!' ]).
	^ DsUnixProcess pid: output trimBoth asInteger log: aLogFile imageFile: anImageFile
]
